# Android and iOS app plan

Status: proposal, December 2026.

The Flutter app in `app/` already has `android/` and `ios/` projects, the
"Folding Table" display name and the brand icons, so the work is less about
porting and more about making it a good phone app, meeting store rules, and
setting up releases. Identity and online features are planned in
[accountless-identity.md](accountless-identity.md) and
[multiplayer-and-ratings-plan.md](multiplayer-and-ratings-plan.md); this
document links to them where the mobile work depends on them.

## Decisions to make first

These are hard or impossible to change after the first store upload.

| Decision | Recommendation | Why |
| --- | --- | --- |
| App id / bundle id | `com.foldingtablegames.cards` (both stores) | Today's `com.foldingtablegames.cards` ties the app to the old repo forever. Store ids can never change. |
| Domain | Use the owned `foldingtable.games` / `foldingtable.cards` (no purchase needed) | Needed for invite links that open the app (Universal Links / App Links), passkeys, the privacy policy URL and a stable server address. |
| Store publisher name | "Folding Table Games" | Needs a D-U-N-S number for an Apple organisation account; an individual account shows Steve's legal name instead. |
| Poker in the store build | Ship it, accept the higher age rating | Texas Hold'em is "simulated gambling": Apple puts that at its top age tier and Google's IARC questionnaire flags it. Alternative: leave Hold'em out of mobile builds and keep everything else at a family rating. |
| License for store builds | Add an App Store exception to the GPL, or keep GPL and accept the risk | The FSF considers App Store terms incompatible with GPL (VLC was pulled in 2011 over this). Steve owns the code so he can ship it, but outside contributions and GPL dependencies need an explicit exception or a contributor agreement. See "License" below. |
| Distribution channels | Google Play, App Store, and F-Droid | F-Droid suits a GPL, no-tracking app and needs no Google services; it requires a build flavor without Play Services (affects Block Store, FCM). |

## Accounts and costs

- Apple Developer Program: USD 99 per year. Organisation enrollment needs a
  D-U-N-S number (free, takes days to weeks).
- Google Play Console: USD 25 once. New personal developer accounts must run
  a closed test with at least 12 testers for 14 days before production
  access (check the current rule when enrolling); organisation accounts are
  exempt.
- A Mac for iOS builds and signing, or macOS runners in GitHub Actions
  (minutes cost more than Linux) or Codemagic's free tier.
- F-Droid: free; builds from source using metadata submitted to
  `fdroiddata`.

## Phase 0: groundwork (1 to 2 weeks)

- [ ] Register the domain; point `api.` at the room server and serve the
      website and `/.well-known/` files from it.
- [x] Change the application id / bundle id and Android `namespace` (`com.foldingtablegames.cards`, v0.2.0).
- [ ] Enroll in Apple Developer Program and Google Play Console.
- [ ] Decide poker and the license exception (table above).
- [ ] Build flavors: `play`, `appstore`, `fdroid` (Dart defines + Gradle
      product flavors) so store-only code stays out of the F-Droid build.
      Android `play` and `fdroid` done (#99, see `docs/fdroid.md`); iOS
      `appstore` still to come.
- [ ] Production server URL baked in with `--dart-define=FTG_SERVER`
      per flavor; a hidden "server" setting for testers.

## Phase 1: make it a good phone app (2 to 4 weeks)

Layout and feel
- [ ] Audit every game in portrait and landscape on a small phone (iPhone SE
      / 360 dp Android), a large phone and a tablet; keep the "layout never
      shifts during a game" rule (`app/test/layout_test.dart`) and add phone
      sizes to it.
- [ ] Safe areas, notches, Dynamic Island, Android gesture bar and
      edge-to-edge (required for apps targeting Android 15+).
- [ ] Touch targets of at least 44 pt / 48 dp; tap-to-play everywhere, drag
      as an extra.
- [ ] Respect system text size up to a sensible cap, and dark mode through
      the theme system.
- [ ] Haptics on deal, play and win (off switch in settings); optional quiet
      sounds, off by default.
- [ ] Native splash screen in brand colours
      ([`flutter_native_splash`](https://pub.dev/packages/flutter_native_splash)).
- [ ] App icons: confirm adaptive and monochrome (Android 13 themed icons)
      and iOS 18 dark/tinted variants from `assets/brand/icons`.

Offline and lifecycle
- [ ] All solo and bot games work with no network; the lobby says "Online
      play unavailable" instead of failing.
- [ ] Save and resume a solo game when the app is backgrounded or killed.
- [ ] On resume, reconnect the WebSocket and rejoin the seat (the server
      already gives 60 seconds of grace); show a "Reconnecting…" banner.
- [ ] Move the name token from `shared_preferences` to the Keychain /
      Keystore ([`flutter_secure_storage`](https://pub.dev/packages/flutter_secure_storage)).

Sharing and invites
- [ ] "Invite" opens the system share sheet with the room link
      ([`share_plus`](https://pub.dev/packages/share_plus)).
- [ ] Show the room code as a QR for people at the same table; scan to join.
- [ ] Universal Links (iOS) and App Links (Android) so
      `https://foldingtable.cards/play?room=CODE` opens the app if
      installed and the web app if not
      ([`app_links`](https://pub.dev/packages/app_links)).

Accessibility
- [ ] VoiceOver / TalkBack labels for every card ("Queen of hearts, playable"),
      pile and button; announce whose turn it is.
- [ ] Large-print deck theme available on mobile; colour-blind-safe suit
      option (four-colour deck).

## Phase 2: identity on mobile (with the server work)

From [accountless-identity.md](accountless-identity.md):

- [ ] Device key pair on first launch; challenge/response sign-in.
- [ ] iCloud Keychain (synchronizable) backup on iOS; Block Store on Android
      Play builds; Auto Backup + recovery words on F-Droid.
- [ ] "Add a device" with QR + short code; camera scanner
      ([`mobile_scanner`](https://pub.dev/packages/mobile_scanner)); approve
      on the old device.
- [ ] Profile screen: name, devices, recovery words, export, **Delete my
      name** (required by both stores).
- [ ] Report name, block player, preset reactions (no free-text chat).

## Phase 3: store compliance

- [ ] Privacy policy and support pages on the website (also linked in-app).
- [ ] Account deletion: in the app and as a web page (Google requires both).
- [ ] Apple App Privacy labels and Google Data safety form: name and game
      results, linked to the name, not used for tracking, not shared, no
      third parties; nothing for guests.
- [ ] Age rating questionnaires (Apple's 2026 system and IARC on Google);
      answer "simulated gambling" honestly if poker ships.
- [ ] Export compliance: the app uses only standard HTTPS/TLS and signature
      checks, so set `ITSAppUsesNonExemptEncryption = NO`.
- [ ] Content rules for usernames (Apple 1.2): filter, report, block, and a
      way to contact us; all covered by phase 2.
- [ ] Target the current Android API level Google Play requires for new apps
      and updates (check each August when the bar moves).
- [ ] iOS privacy manifest (`PrivacyInfo.xcprivacy`) declaring required-reason
      APIs such as `UserDefaults` used by `shared_preferences`; check that
      every plugin ships its own.
- [ ] No ads, no IDFA, no App Tracking Transparency prompt needed.

## Phase 4: builds and releases

- [ ] Android: upload key in GitHub secrets, Play App Signing on, signed
      `.aab` built in CI; internal testing track on every `dev` merge.
- [ ] iOS: signing via an App Store Connect API key in CI (fastlane `match`
      or Xcode automatic signing); TestFlight build on every `dev` merge.
- [ ] Version numbers from git tags (`v1.2.3` → `1.2.3+<run number>`).
- [ ] F-Droid metadata (`fastlane/metadata/android/...` in the repo, then a
      merge request to `fdroiddata`); reproducible build if feasible.
      Listing files and a draft recipe are in the repo (#99,
      `docs/fdroid.md`); the merge request is still to come.
- [ ] Integration tests (`integration_test`) for: start each game vs bots,
      join a room on a local server, reconnect after background. Run on an
      Android emulator in CI; iOS simulator on a macOS runner weekly.
- [ ] Crash reporting: none by default. If needed later, an opt-in
      self-hosted option (e.g. GlitchTip) rather than a third-party SDK.

## Phase 5: store listings and launch

- [ ] Screenshots per device class (6.9" and 6.5" iPhone, 13" iPad, Android
      phone and 7"/10" tablet) from the existing screenshot scripts.
- [ ] Short and long descriptions leading with "No accounts. No ads. Classic
      card games."; feature graphic (1024×500) from the brand banners.
- [ ] Closed beta: Play closed test (12+ testers, 14 days) and TestFlight
      external group; collect feedback in GitHub issues.
- [ ] Server ready for launch traffic: uptime check, backups of the store
      file, and either a reliable home-lab setup or a small VPS (see the
      multiplayer plan).
- [ ] Release to production in stages (Play staged rollout 10% → 100%;
      App Store phased release).

## License

Folding Table Games is GPL-3.0-or-later. Shipping a GPL app on the App Store
is legally untested: the FSF's position is that Apple's usage rules add
restrictions the GPL forbids. Practical options:

1. **Add an additional permission** (GPL section 7) that allows distribution
   through app stores whose terms restrict redistribution. Steve can add this
   for his own code now; it must be in place before accepting outside
   contributions, or contributors must agree to it.
2. **Contributor agreement** that lets the project relicense store builds.
3. **Do nothing**: Steve, as sole copyright holder, ships the binary himself.
   Fine until someone else's GPL code is in the app.

All current third-party Dart dependencies are permissive (MIT/BSD/Apache),
which keeps option 1 simple. Update `CREDITS.md` for each new package added
by this plan.

## Rough timeline

| Weeks | Work |
| --- | --- |
| 1–2 | Phase 0 decisions, accounts, ids, domain, flavors |
| 3–6 | Phase 1 phone polish, offline, invites, accessibility |
| 5–8 | Phase 2 identity (in parallel with the server work) |
| 8–9 | Phase 3 compliance, Phase 4 CI and signing |
| 9–11 | Closed beta (Play needs 14 days) |
| 12 | Staged launch |
