# Build-time settings

Pass one of these to `flutter run` or `flutter build` with
`--dart-define-from-file=config/<name>.json`. Android builds also need
`--flavor play` or `--flavor fdroid` (see `docs/android-development.md`).

| File | Server | Use |
| --- | --- | --- |
| `android-emulator.json` | `http://10.0.2.2:8080` | Android emulator talking to `dart run bin/server.dart` on the same PC (10.0.2.2 is the host PC as seen from the emulator). Debug builds only: release builds refuse plain HTTP. |
| `production.json` | `https://foldingtable.cards` | Store and release builds, including F-Droid's. |

Without a file, phone builds use `http://localhost:8080`, which on a phone
is the phone itself, so online play won't connect. Solo and bot games work
either way.
