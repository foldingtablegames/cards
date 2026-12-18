# Optional accounts

Status: built, December 2026. Replaces the "device keys first, passkeys
later" order proposed in [accountless-identity.md](accountless-identity.md):
Steve chose passkeys first, then recovery codes and QR device linking, an
optional recovery email, and social sign-in only if players ask for it.

Privacy rules are in [PRIVACY.md](../PRIVACY.md). This page is how it works.

## Three levels, each optional

| Level | What it takes | What it gives | What the server keeps |
| --- | --- | --- | --- |
| Guest | Nothing | Every game, solo and online | Nothing (the table, in memory) |
| Name | Type a username | Leaderboards, ratings, high scores | Name, hashed device tokens, device labels, results |
| Account | One passkey prompt | The name on every device, recovery, profile, rating history, friends and invites | + passkey public keys, hashed recovery code, optional email hash, friends, history |

An account is a name that has a passkey. Upgrading keeps everything the name
already had: ratings, scores, and the browser it was claimed in.

## Sign-in methods

- **Passkey** (WebAuthn, discoverable credential, `attestation: "none"`).
  The passkey's user handle is a random id, not the name. Sign-in asks for
  no username: the browser offers the passkeys it has for the site.
  Signatures are ES256 or RS256, checked in `server/lib/src/webauthn.dart`
  with PointyCastle. A sign counter that goes backwards is refused (synced
  passkeys always report 0, which is fine).
- **Another device.** A signed-in device shows a QR code and an 8-character
  code (5 minutes, single use). The new device scans or types it, then the
  old device must tap Allow. The QR code is a link (`?link=CODE`), so any
  phone camera opens it. Works for plain names too.
- **Recovery code.** `XXXXX-XXXXX-XXXXX-XXXXX` from a 32-letter alphabet
  (100 bits). Shown once; only the hash is stored. Using it signs in and
  issues a new code. Older `name:token` codes still work.
- **Recovery email (optional, off unless the server has SMTP).** Stored as
  HMAC-SHA256 with a server secret. Sign-in links work once for 15 minutes.
  The answer is the same whether or not the address is known.

Every sign-in adds a **device**: its own random token (only the hash is
kept), a coarse label such as "Chrome on Android", and the day it was last
used. Devices can be signed out one by one. At most 20 per name.

## Data controls

The account screen has **Download my data** (`/api/account/export`, a JSON
file of everything stored, with hashes left out) and **Delete my account**
(`/api/account/delete`: removes the name, devices, passkeys, ratings,
history, high scores and friend links, and frees the name).

## Perks for accounts

- Name, ratings and scores on every device.
- Full rating history (500 points per game) and a profile, private unless
  switched on. `GET /api/players/<name>` returns `{"private": true}` for
  everyone else.
- Friends: add by name; two players who add each other are friends. Friends
  see each other online (the app keeps a small WebSocket open while it is
  open, accounts only) and can invite each other to a table.

Ideas for later: account-only ranked queues, friend-only tables, social
sign-in (Apple, Google, Discord) asking only for the provider's user id.

## API

All POST bodies are JSON. "Signed in" means the body has `name` and `token`.

| Endpoint | Body | Answer |
| --- | --- | --- |
| `GET /api/account/config` | | `{passkeys, email}` |
| `POST /api/account` | signed in | name, devices, passkeys, friends, requests, history, ratings |
| `POST /api/account/passkey/options` | signed in | `{challenge, publicKey}` for `navigator.credentials.create` |
| `POST /api/account/passkey` | signed in, `challenge`, `credential`, `label` | summary, plus `recoveryCode` the first time |
| `POST /api/account/passkey/remove` | signed in, `id` | summary |
| `POST /api/signin/options` | | `{challenge, publicKey}` for `navigator.credentials.get` |
| `POST /api/signin/passkey` | `challenge`, `credential`, `label` | `{name, token}` |
| `POST /api/account/recovery` | signed in | `{recoveryCode}` (replaces the old one) |
| `POST /api/signin/recovery` | `name`, `code`, `label` | `{name, token, recoveryCode}` |
| `POST /api/account/email` | signed in, `email` (empty removes) | summary |
| `POST /api/signin/email` | `email` | `{ok: true}` always |
| `POST /api/signin/ticket` | `ticket`, `label` | `{name, token}` |
| `POST /api/link/start` | signed in | `{code, expires}` |
| `POST /api/link/status` | signed in, `code` | `{state, label}` |
| `POST /api/link/approve` | signed in, `code`, `approve` | summary |
| `POST /api/link/redeem` | `code`, `label` | `{request, name}` |
| `POST /api/link/claim` | `request` | `{state}`, then `{state: approved, name, token}` |
| `POST /api/account/device/remove` | signed in, `id` | summary |
| `POST /api/account/profile` | signed in, `public` | summary |
| `POST /api/friends/add` / `remove` | signed in, `friend` | summary |
| `POST /api/account/export` | signed in | everything stored |
| `POST /api/account/delete` | signed in | `{ok: true}` |
| WebSocket `{"t": "invite", "to": name}` | at a table, mutual friends | friend gets `{"t": "invite", from, code, game}` |

Sign-in, recovery and link-code attempts are rate limited per caller (in
memory, never stored). Recovery is also limited per name, email links per
address.

## Running a server

| Variable | Default | Meaning |
| --- | --- | --- |
| `CARDHOUSE_RP_ID` | domain of the page | Passkey domain. **Set it** (e.g. `foldingtable.cards`) on a public server: passkeys are tied to it for good, and a fixed value refuses other origins. |
| `CARDHOUSE_APP_URL` | none | Web app address for emailed links. Email stays off without it, so a forged `Origin` can't redirect a link. |
| `CARDHOUSE_SECRET` | random, in `DATA_DIR/secret.key` | Key for email hashes. Back it up with the data: lose it and saved emails stop matching. |
| `CARDHOUSE_SMTP_HOST`, `_PORT` (587), `_USER`, `_PASS`, `_FROM` | none | SMTP for recovery emails. Port 465 uses TLS from the start. |

Passkeys need HTTPS (or `localhost`). They are bound to the domain, so
moving the app to a new domain means players add a new passkey there (their
devices and recovery codes keep working).

## The web app

- `app/web/passkeys.js` wraps `navigator.credentials` and turns binary
  fields into base64url; `app/lib/services/passkeys*.dart` call it through
  `dart:js_interop`. Other platforms get a stub until the mobile apps add
  native passkeys (Credential Manager / ASAuthorization, which also need
  `assetlinks.json` and `apple-app-site-association` on the domain).
- `app/lib/ui/account_screen.dart`, `name_dialog.dart` (claim and sign in),
  `link_device.dart` (QR, code, approval) and `privacy.dart` (the promise,
  shown on the home screen, every name dialog and the About box).
- The web build uses `--no-web-resources-cdn` and points Flutter's fallback
  fonts at the app's own server (`web/flutter_bootstrap.js`), so the app
  makes no requests to Google or anyone else.

## Testing

`server/test/accounts_test.dart` plays a passkey provider with a real P-256
key and covers registration, sign-in, wrong origin and domain, tampered
signatures, recovery, linking, email links, profiles, friends, export,
delete and old stores. The whole flow was also run in Chromium with a
virtual authenticator (create account, sign in on a second browser, link a
third by code).
