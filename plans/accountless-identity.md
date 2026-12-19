# Accountless identity across web, Android and iOS

Status: proposal, December 2026. **Superseded:** optional accounts were
built passkeys-first; see [accounts.md](accounts.md) and
[PRIVACY.md](../PRIVACY.md).

Folding Table promises "no account necessary". This document looks at how to
keep that promise once the same player may use the web app, an Android phone
and an iPhone, and recommends an approach that asks nothing of players who
don't want it and stays light on the server.

## Where we are today

- Anyone can play any game, solo or online, as a guest. Nothing is stored
  about guests on the server beyond the table they are sitting at.
- A player who wants a leaderboard entry **claims a username**. The server
  (`server/lib/src/store.dart`) generates a random 24-byte token, stores only
  its SHA-256 hash, and returns the token to the client, which keeps it in
  `shared_preferences` (`app/lib/services/profile.dart`).
- The **recovery code** (`name:token`) is the only way to move a name to
  another device. Lose it and the device, and the name is gone.

This is already a good model: no email, no password, no third party. Its weak
points are all about devices:

1. The token is a bearer secret. Anyone who sees the recovery code owns the
   name, and the code never changes.
2. Moving to a new device means finding and typing a long code.
3. Uninstalling the app (or clearing browser data) loses the name unless the
   player saved the code.
4. One name has one token, so "my phone and my laptop" both hold the same
   secret, and there is no way to sign one device out.

## What we want

- Guests stay guests. Claiming a name stays optional and takes one step.
- A claimed name works on any number of devices, on any platform.
- Getting a name onto a new device takes seconds, not a typed secret.
- Reinstalling or replacing a phone keeps the name without the player doing
  anything, where the platform allows it.
- The server learns no personal data: no email, phone number, real name or
  platform account id.
- No new paid services or third-party SDKs on the critical path. Everything
  runs inside the existing Dart server and its JSON (later SQLite) store.

## Options considered

| Option | Player effort | Privacy | Cross-platform | Server cost | Verdict |
| --- | --- | --- | --- | --- | --- |
| A. Keep bearer token + recovery code | Copy/paste a code | Excellent | Yes, manually | None | Keep as the fallback |
| B. Per-device keys + device linking (QR / short code) | Scan a QR once per device | Excellent | Yes | Tiny (store public keys) | **Recommended core** |
| C. Platform key backup (iCloud Keychain, Android Block Store) | None | Good (E2E-encrypted by the platform) | Within one platform | None | **Recommended add-on** |
| D. Passkeys (WebAuthn) as an optional "backup key" | One system prompt | Very good | Yes (synced passkeys, QR "hybrid" sign-in) | Small (WebAuthn verify) | Optional later phase |
| E. Email magic link / one-time code | Check inbox each new device | Collects email | Yes | Needs an email sender, deliverability, abuse handling | Rejected |
| F. Sign in with Apple / Google | One tap | Platform knows the player plays; we get a stable id | Partly (Apple on Android is awkward) | OAuth flows, keys, App Store rule 4.8 interplay | Rejected |
| G. Game Center / Play Games Services | None on its own platform | Platform-tied ids | **No**, iOS and Android don't talk | SDKs, console setup | Possible later for achievements only |
| H. Hosted auth (Firebase Anonymous Auth, Supabase, etc.) | None | Third party sees every player | Same as B | Vendor dependency, Google Play Services on Android | Rejected |

### Why not email or Sign in with Apple/Google?

They solve recovery by tying the name to an outside identity, which is the
thing "no account" is meant to avoid. They also bring obligations: an email
sender and its abuse handling, OAuth secrets, and on iOS any third-party
social login means also offering Sign in with Apple (or an equivalent
privacy-preserving option). None of that is needed if devices can vouch for
each other.

### Why not Game Center / Play Games?

They are zero-effort on their own platform but cannot carry a name from an
iPhone to an Android phone or the web, which is the point of this work. They
could later mirror achievements or let a player "Share to Game Center", but
they should never be the identity.

## Recommendation

**Your name lives in your devices.** Each device holds its own private key;
the server only knows the public keys that may speak for a name. Devices add
each other by scanning a QR code. The platform's own encrypted backup quietly
restores the key after a reinstall or on a new phone. The recovery code stays
as the last resort. Passkeys can be added later for players who want a
"forever" backup without writing anything down.

### 1. Device keys (replaces the bearer token)

- On first launch the app makes an **Ed25519 key pair** (Dart package
  [`cryptography`](https://pub.dev/packages/cryptography), works on web,
  Android and iOS). It never leaves the device except through the backups in
  section 3.
- Claiming a name sends the **public key**. The server stores
  `name → [ {deviceId, publicKey, label, addedAt, lastSeen} ]`.
- Every connection starts with a challenge: the server sends a random nonce
  over the WebSocket (or `GET /api/challenge` for HTTP calls); the client
  signs it; the server checks the signature against the name's device list
  and issues a short-lived session token (in memory only, 24 hours).
- Guests also get a key pair, so a guest who later claims a name keeps their
  local history and doesn't need a new key.
- **Migration:** existing `name:token` holders keep working. The next time a
  client with a valid old token connects, it registers its new public key and
  the old token is retired once every known device has upgraded (or after 90
  days).

What this buys: nothing secret ever crosses the network after setup, each
device can be signed out on its own ("Devices" list in the profile screen),
and a stolen recovery code can be revoked.

### 2. Linking a device (the cross-platform piece)

From a device that already has the name, the player taps **Add a device**:

1. The server creates a one-time link ticket (random 128-bit id, valid 5
   minutes, single use) and the app shows it as a **QR code** plus a **short
   code** (8 characters from an unambiguous alphabet, e.g. `K7QM-4XPD`) for
   when the camera isn't handy, such as a desktop browser.
2. On the new device the player picks **I already have a name**, scans the QR
   or types the code. The new device sends its public key with the ticket.
3. The old device shows "Add *Pixel 9* to **steve**?" and the player taps
   Allow. (This confirmation stops someone who glimpsed the code from
   slipping in.) The server adds the key and both devices are done.

This is the same pattern people already know from WhatsApp Web, Signal and
streaming-TV sign-ins. It works between any mix of web, Android and iOS, and
needs only a few rate-limited endpoints:

```
POST /api/link            (signed) → { ticket, shortCode, expires }
POST /api/link/redeem     { shortCode | ticket, publicKey, label } → { pending }
POST /api/link/approve    (signed) { ticket, approve: bool }
GET  /api/devices         (signed) → device list
DELETE /api/devices/<id>  (signed)
```

Approval travels over the existing WebSocket, so no push service is needed.

### 3. Quiet backup through the platform (no effort at all)

The private key (or a small "name bundle": name, key, settings) is also
stored where the platform will restore it:

- **iOS / iPadOS / macOS:** a Keychain item with
  `kSecAttrSynchronizable = true` and `kSecAttrAccessibleAfterFirstUnlock`.
  It survives reinstalling the app and syncs through iCloud Keychain to the
  player's other Apple devices, end-to-end encrypted.
  ([`flutter_secure_storage`](https://pub.dev/packages/flutter_secure_storage)
  supports the synchronizable flag.)
- **Android (Play builds):** Google's
  [Block Store](https://developer.android.com/identity/block-store) keeps up
  to 4 KB per app, survives reinstalls, and is restored to a new Android
  phone during device setup; with a screen lock it is end-to-end encrypted.
  Flutter wrapper:
  [`play_services_block_store`](https://pub.dev/packages/play_services_block_store),
  or a ~50-line platform channel. Android's newer
  [Restore Credentials](https://developer.android.com/identity/sign-in/restore-credentials)
  API is a possible replacement once it settles.
- **Android (F-Droid build, no Google Play Services):** fall back to Android
  Auto Backup of the key file plus the recovery code. Block Store goes behind
  a build flavor so the F-Droid build stays free of proprietary code.
- **Web:** IndexedDB with a non-extractable WebCrypto key where supported,
  otherwise `localStorage`. Browsers clear storage, so the web app nudges
  named players once to link a phone or save the recovery code.

When a backed-up key is restored, the device signs in as the same device. No
prompt, no code.

### 4. Recovery code (kept, made safer)

- Shown as words, not base64 (e.g. 10 words from the EFF short list) so it
  can be written down or read aloud. Format:
  `steve · maple-orbit-lantern-…`.
- It is a **separate recovery key**, registered like a device but marked
  "recovery". Using it adds the new device and offers to issue a fresh code,
  which revokes the old one.
- Offered once after claiming a name ("Save this if you might switch
  phones"), and always available under Profile. Never required.

### 5. Passkeys (optional, later)

For players who want a backup that follows them without writing anything
down, **Add a passkey** registers a WebAuthn credential for the name. The
username is the passkey's user handle; no email. Passkeys sync through iCloud
Keychain, Google Password Manager or a password manager, and can sign in on
another platform with the phone-scans-QR "hybrid" flow, so they double as
cross-platform recovery.

Cost: WebAuthn verification on the server (a Dart WebAuthn library or ~300
lines of CBOR/COSE parsing), plus platform setup: an `apple-app-site-association`
file with `webcredentials`, and Digital Asset Links on Android, both served
from our domain. Flutter client:
[`passkeys`](https://pub.dev/packages/passkeys) or
[`credential_manager`](https://pub.dev/packages/credential_manager). Worth
doing only after the domain is settled and steps 1 to 4 have shipped.

## What players see

| Player | What happens |
| --- | --- |
| Guest | Opens the app and plays. Nothing to set up, ever. |
| Wants a leaderboard name | Taps "Pick a name", types it. Done. |
| Gets a new iPhone / Android phone | Name is already there after the platform restores the backup. |
| Also plays on the web or another platform | "Add a device" on the phone, scan QR on the other screen, tap Allow. |
| Lost every device | Recovery code or passkey brings the name back; otherwise picks a new name. |
| Wants out | Profile → Delete my name: removes the name, keys, ratings and scores from the server (see store requirements below). |

## Server changes, in order

1. Add `devices` to `PlayerRecord`; keep `tokenHash` for migration.
2. Challenge/response on WebSocket hello and a `GET /api/challenge` +
   signed-request header for HTTP; in-memory session tokens.
3. Link ticket endpoints with per-IP and per-name rate limits (e.g. 5 link
   tickets per hour per name, 20 redeem attempts per hour per IP).
4. Device list and revoke endpoints.
5. `DELETE /api/me` (signed) and `GET /api/me/export` (signed, JSON).
6. Move the store from one JSON file to SQLite once device rows and match
   history make the file large (see the multiplayer plan).

Rough size: a few hundred lines of Dart on the server, one new profile screen
and a QR scanner in the app.

## Store and legal requirements this satisfies

- **Apple 5.1.1(v)** and **Google Play's account deletion policy**: apps that
  let users create an account must let them delete it in the app, and Google
  also wants a web link for deletion. A claimed name counts, so "Delete my
  name" goes in the profile screen and on the website.
  ([Apple](https://developer.apple.com/support/offering-account-deletion-in-your-app),
  [Google](https://support.google.com/googleplay/android-developer/answer/13327111))
- **Apple 4.8 (login services):** we offer no third-party login, so Sign in
  with Apple is not required.
- **Privacy labels / Data safety:** we collect a user-chosen name and game
  results, linked to that name, not used for tracking, no third parties.
  Guests: nothing collected.
- **No personal data** means GDPR/CCPA exposure stays minimal, but we still
  need a privacy policy page (website) that says exactly this.

## Open questions for Steve

1. Domain: passkeys, universal links and app links all need a domain we
   control — we have `foldingtable.games` and `foldingtable.cards` (and
   `foldingtable.app`/`.fun`); the mobile app should use one of these.
2. Should a name that hasn't been seen for, say, 2 years be released? (Keeps
   good names available; costs a few players their old name.)
3. Are recovery words worth the change from today's code, or keep the code
   format and only add device linking?
