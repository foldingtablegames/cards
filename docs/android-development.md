# Android development

The Android app is the same Flutter app as the web build (`app/`), packaged
for Android. Work on it happens on the **`dev-android`** branch, which
goes into a `staging/v{VERSION}` branch for release like any other feature
work. The roadmap (store rules, phone polish, releases) is in
[plans/mobile-app-plan.md](../plans/mobile-app-plan.md).

## Set up a Windows 11 PC

From a normal PowerShell window in the repository:

```powershell
git switch dev-android
powershell -ExecutionPolicy Bypass -File tool\windows\setup-android.ps1
```

The script uses `winget` and is safe to run again. It:

1. Installs Git, Microsoft OpenJDK 21 and Android Studio (skip Studio with
   `-NoAndroidStudio`).
2. Clones Flutter stable to `%USERPROFILE%\dev\flutter` (or reuses the
   Flutter on your PATH; change with `-FlutterRoot`).
3. Installs the Android SDK command-line tools to
   `%LOCALAPPDATA%\Android\Sdk` (Android Studio's default, so both share
   it), then platform tools, the emulator, SDK platform 36, build tools and
   a Google Play system image (x86_64, or arm64 on Arm PCs).
4. Asks you to accept the SDK licenses (`-AcceptLicenses` accepts them
   without showing them).
5. Turns on **Windows Hypervisor Platform** if the emulator can't use
   hardware acceleration. That step asks for administrator rights and
   needs a restart. Virtualization must also be enabled in the BIOS/UEFI.
6. Creates two emulators, `FoldingTable_Phone` (Pixel) and
   `FoldingTable_Tablet` (Pixel Tablet; skip with `-NoTablet`).
7. Sets `JAVA_HOME`, `ANDROID_HOME` and PATH for your user, runs
   `flutter pub get` in `app/` and finishes with `flutter doctor`.

Open a new terminal afterwards so the PATH changes apply. Budget about
15–20 GB of disk for the SDK, images and Gradle caches.

## Set up Android Studio

`tool\windows\setup-android-studio.ps1` wires the repository into Android
Studio so the app can be built, tested and debugged from the IDE. It checks
the toolchain, points `PUB_CACHE` at a folder on the repository's drive (the
Android Gradle plugin can't relate plugin paths across drive roots), checks
the Flutter and Dart plugins (`-InstallPlugins` installs them for you), and
writes run configurations under `app/.idea` that bake in the server config
from `app/config`. It is safe to run again.

```powershell
powershell -ExecutionPolicy Bypass -File tool\windows\setup-android-studio.ps1
```

Then open `File > Open > <repo>\app`, pick an emulator and the
`app (android emulator)` run configuration, and press Run.

## Everyday commands

`tool\windows\android.ps1` wraps the common steps:

| Command | What it does |
| --- | --- |
| `android.ps1 run` | Boots the phone emulator if needed and runs the app with hot reload (`r` reload, `R` restart, `q` quit). |
| `android.ps1 run -Avd FoldingTable_Tablet` | Same on the tablet. |
| `android.ps1 server` | Starts the local game server on port 8080 in a new window, for online play in the emulator. |
| `android.ps1 screenshot` | Saves a PNG of the emulator screen to `build\screenshots\`. |
| `android.ps1 build` / `build -Release` / `build -Release -Bundle` | Debug APK, release APK, or the `.aab` that Google Play takes. Add `-Flavor fdroid` for the F-Droid build. |
| `android.ps1 install` | Builds a debug APK and installs it, without the debugger attached. |
| `android.ps1 devices` / `doctor` | Lists emulators and devices / runs `flutter doctor -v`. |

The plain Flutter commands work too, from `app/`. Android builds need a
flavor (see [Store flavors](#store-flavors)):

```powershell
flutter emulators --launch FoldingTable_Phone
flutter run --flavor play --dart-define-from-file=config/android-emulator.json
```

In VS Code or Android Studio (with the Flutter plugin), pick the emulator
from the device list and add `--flavor play --dart-define-from-file=config/android-emulator.json`
to the run arguments.

## Store flavors

The app has one Gradle product flavor per store, both with the same
application id:

- **`play`**: Google Play and everyday development. Release builds without
  `key.properties` are signed with the debug key.
- **`fdroid`**: F-Droid, which builds the app from source and signs it
  itself. Release builds without `key.properties` are unsigned. This flavor
  must never contain Google Play services, Firebase or any other closed
  library; [F-Droid](fdroid.html) explains the rules and how to check a build.

Pass `--flavor play` or `--flavor fdroid` to `flutter run`, `flutter build`
and `flutter install`. The scripts pass `play` unless you add `-Flavor fdroid`.
Debug APKs come out as `app-play-debug.apk` or `app-fdroid-debug.apk`.

## Which server the app talks to

Phone builds have no page address to fall back on, so the server is baked in
at build time from `app/config/` (see [its README](../app/config/README.md)):

- `-Server local` (default for `run`): `http://10.0.2.2:8080`, which is the
  PC running `android.ps1 server`, as seen from the emulator. Plain HTTP is
  allowed only in debug builds (`app/android/app/src/debug/res/xml/network_security_config.xml`).
- `-Server prod` (default for release builds): `https://foldingtable.cards`.
- `-Server none`: no server; solo and bot games still work.

On a real phone over USB, use `prod`, or run `adb reverse tcp:8080 tcp:8080`
and build with `--dart-define=FTG_SERVER=http://localhost:8080`.

## What's set up in `app/android`

- **Application id `com.foldingtablegames.cards`**, the same as the iOS
  bundle id. Debug
  builds add `.debug` and show as "Folding Table (dev)", so they can sit
  next to a store install. The id can't change after the first Play upload.
- Phones stay in portrait: a screen under 600 dp on its shortest side is
  locked upright (`app/lib/ui/orientation.dart`). The tables fit a phone
  on its side (issue #72), but only with cards about half their upright
  size, so landscape waits for a layout made for it. Tablets and unfolded
  foldables still rotate.
- `INTERNET` permission in the main manifest (release builds need it for
  online play; Flutter's template only adds it to debug).
- Adaptive launcher icon with the Android 13 themed (monochrome) layer,
  from `assets/brand/icons/android`.
- Launch screen in brand colours: Paper, or Ink in dark mode, including the
  Android 12+ system splash.
- `play` and `fdroid` product flavors ([Store flavors](#store-flavors)).
- Release signing from `android/key.properties`. Without it, `play` release
  builds fall back to the debug key so they still run, and `fdroid` release
  builds stay unsigned.

## Release signing

Create an upload key once and keep it safe (losing it means asking Google
to reset it):

```powershell
keytool -genkey -v -keystore $env:USERPROFILE\keys\foldingtable-upload.jks `
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Then create `app/android/key.properties` (git-ignored, never commit it):

```properties
storeFile=C:\\Users\\YOU\\keys\\foldingtable-upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

With Play App Signing on, Google holds the real app signing key and this
one only signs uploads. CI signing (key in GitHub secrets) is phase 4 of the
mobile plan.

## CI

Every push and PR builds a `play` debug APK in GitHub Actions (`android`
job in `.github/workflows/ci.yml`) and attaches it to the run as
`folding-table-debug-apk` for 14 days, so you can sideload a build without
a local setup. The same job builds the `fdroid` release APK with no signing
key, as F-Droid will, and checks it with `tool/fdroid-check.sh`.

## Troubleshooting

- **Emulator is very slow or won't start:** run
  `emulator -accel-check`. It should say WHPX is usable. If not, turn on
  Windows Hypervisor Platform and virtualization in the BIOS, then restart.
- **`flutter doctor` says cmdline-tools or licenses are missing:** run
  `flutter doctor --android-licenses`.
- **First build takes ages:** Gradle downloads the NDK and dependencies on
  the first build only.
- **Online play doesn't connect in the emulator:** start the server with
  `android.ps1 server` and run with `-Server local`. Windows may ask to let
  Dart through the firewall; allow private networks.
