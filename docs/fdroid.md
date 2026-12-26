# F-Droid

Folding Table is meant to ship on [F-Droid](https://f-droid.org/) as well as
Google Play (issue [#99](https://github.com/foldingtablegames/cards/issues/99)).
F-Droid doesn't take uploaded APKs: its build server checks out a release
tag, builds the app from source and signs it. This page covers what the
repository does to make that work, and how to try the same build yourself.

## The `fdroid` flavor

The Android app has two Gradle product flavors
(`app/android/app/build.gradle.kts`), both with the application id
`com.foldingtablegames.cards`:

| Flavor | For | Release signing without `key.properties` |
| --- | --- | --- |
| `play` | Google Play and sideloading | Debug key, so `flutter run --release` works |
| `fdroid` | F-Droid | None: the APK is unsigned, as F-Droid expects |

With a `key.properties` (see [Android development](android-development.html#release-signing)),
both flavors sign with the upload key.

The rule for the `fdroid` flavor: **no closed-source code at all**, not even
unused. That means no Google Play services, Firebase (including FCM push),
Play Core, Play Integrity, Google's Block Store or any analytics or ads SDK.
F-Droid scans the dependency tree, so a runtime check is not enough:

- An Android library only the Play build needs goes in as
  `playImplementation(...)` in `app/android/app/build.gradle.kts`, never
  `implementation(...)`.
- A Flutter plugin that pulls in such a library can't go in `pubspec.yaml`,
  because every flavor gets every plugin. Find a free alternative, or keep the
  feature behind an interface with the Play-only part in Play-only Gradle code.
- Dart code can tell the flavors apart with `appFlavor` from
  `package:flutter/services.dart` (`'play'` or `'fdroid'`).

Every Android library the app uses today is free software (AndroidX, the
Kotlin standard library and the Flutter embedding); see
[CREDITS.md](https://github.com/foldingtablegames/cards/blob/main/CREDITS.md).
AGP's encrypted "dependency metadata" block, which F-Droid also rejects, is
left out of APKs (`dependenciesInfo` in the same file); Google Play reads it
from the app bundle instead.

## Building it yourself

From a clean checkout, with no `app/android/key.properties`:

```sh
cd app
flutter pub get
flutter build apk --release --flavor fdroid --dart-define-from-file=config/production.json
../tool/fdroid-check.sh build/app/outputs/flutter-apk/app-fdroid-release.apk
```

`tool/fdroid-check.sh` fails if the APK is signed, carries an APK Signing
Block, or contains classes from Google Play services, Firebase, Play Core or
similar libraries. It needs the Android SDK's `dexdump` (set `ANDROID_HOME`).
The `android` job in [CI](https://github.com/foldingtablegames/cards/blob/main/.github/workflows/ci.yml)
runs exactly these steps on every pull request.

On Windows, `tool\windows\android.ps1 build -Release -Flavor fdroid` does the
build step.

## Store listing

The listing text and pictures live in
`fastlane/metadata/android/en-US/`, the layout both F-Droid and Google Play's
`fastlane supply` read:

| File | What it is | Limit |
| --- | --- | --- |
| `title.txt` | App name | 50 characters |
| `short_description.txt` | One line under the name | 80 characters |
| `full_description.txt` | The description; F-Droid allows simple HTML (`<b>`, `<ul>`, `<li>`) | 4000 characters |
| `changelogs/<versionCode>.txt` | What's new in that release; `default.txt` is used when there's none | 500 characters |
| `images/icon.png` | 512 x 512 icon, copied from `assets/brand/icons/web/Icon-512.png` | |
| `images/featureGraphic.png` | 1024 x 500 banner, drawn by `assets/brand/source/feature_graphic.py` | |
| `images/phoneScreenshots/` | 1080 x 1920 phone screenshots | Play: at most 2:1 |

The screenshots are drawn by a widget test with the real fonts. From `app/`:

```sh
flutter test tool/store_screenshots_test.dart
```

Deals are random, so each run gives new hands; look them over before
committing. Add a changelog file named after the release's `versionCode` with
each release.

## Submitting to F-Droid

The app is listed through a metadata file in the
[fdroiddata](https://gitlab.com/fdroid/fdroiddata) repository, added by a
merge request there. This is a starting point for
`metadata/com.foldingtablegames.cards.yml`. Check it with `fdroid lint` and
`fdroid build` (see F-Droid's
[quick start guide](https://f-droid.org/docs/Submitting_to_F-Droid_Quick_Start_Guide/))
before opening the merge request, and fill in the version from the release
being submitted:

```yaml
Categories:
  - Games
License: GPL-3.0-or-later
AuthorName: Folding Table Games
WebSite: https://foldingtable.games
SourceCode: https://github.com/foldingtablegames/cards
IssueTracker: https://github.com/foldingtablegames/cards/issues
Changelog: https://github.com/foldingtablegames/cards/releases

AutoName: Folding Table

RepoType: git
Repo: https://github.com/foldingtablegames/cards.git

Builds:
  - versionName: X.Y.Z
    versionCode: N
    commit: vX.Y.Z
    subdir: app
    output: build/app/outputs/flutter-apk/app-fdroid-release.apk
    srclibs:
      - flutter@stable
    rm:
      - app/ios
    prebuild:
      - flutterVersion=$(sed -n -E 's/^ARG FLUTTER_VERSION=(.*)$/\1/p' ../Dockerfile)
      - '[[ $flutterVersion ]] || exit 1'
      - git -C $$flutter$$ checkout -f $flutterVersion
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter config --no-analytics
      - $$flutter$$/bin/flutter pub get
    scandelete:
      - app/.pub-cache
    build:
      - export PUB_CACHE=$(pwd)/.pub-cache
      - $$flutter$$/bin/flutter build apk --release --flavor fdroid --dart-define-from-file=config/production.json
    ndk: r28c

AutoUpdateMode: Version
UpdateCheckMode: Tags ^v\d+\.\d+\.\d+$
UpdateCheckData: app/pubspec.yaml|version:\s.+\+(\d+)|.|version:\s(.+)\+
CurrentVersion: X.Y.Z
CurrentVersionCode: N
```

Notes on the recipe:

- The Flutter version comes from the `Dockerfile` (`ARG FLUTTER_VERSION`),
  so the F-Droid build uses the same Flutter as the web release.
- `UpdateCheckMode` only follows final release tags (`v0.3.0`), not release
  candidates (`v0.3.0-rc1`).
- The `versionCode` comes from the `+N` part of `version:` in
  `app/pubspec.yaml`. It must go up with every release, or F-Droid and Google
  Play won't offer the update. See "Before the first submission" below.
- The Android Gradle Plugin in use needs Java 17 or newer (CI builds with
  21). If F-Droid's build server has an older default, add a `sudo:` step
  that installs a newer JDK.
- `ndk: r28c` matches Flutter's default NDK (28.2.13676358); the
  `shared_preferences` plugin builds a small native library with it.
- Online play talks to the official server, which is free software too, so
  no anti-features are expected (no ads, tracking or closed network service).

## Before the first submission

- **Version codes.** The release workflow starts each version at `+1`
  (`0.2.0+1`, `0.2.1+1`), so the `versionCode` doesn't go up between
  releases yet. Pick one scheme for every store before the first upload.
- **Signatures.** F-Droid signs with its own key, so a user can't update an
  F-Droid install from Google Play or the other way round. To ship one
  signature everywhere, the build must be reproducible: F-Droid then checks
  its build against the APK the project signs and publishes on GitHub
  Releases, and ships that one (`Binaries:` in the recipe).
- **Release tag.** F-Droid builds from a `vX.Y.Z` tag, so the Android work
  has to reach `main` in a release first.
