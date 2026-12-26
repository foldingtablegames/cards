# Credits

Folding Table Games stands on the shoulders of a lot of free and open-source
software. This page lists the projects it is built with, the licenses they
are shared under, and where to find them.

## Thank you

To every developer, maintainer, translator, tester and documentation writer
behind the projects below: **thank you.** Your work is the reason a small
project like Folding Table Games can exist at all. Each of these projects was given
away so that others could learn from it and build on it, and we're grateful.

## Support free and open-source software

If you enjoy Folding Table Games, please consider giving something back to the
projects that make it possible:

- **Star, share and report.** A star, a kind word, or a clear bug report
  helps maintainers more than you might think.
- **Contribute.** Fix a typo in the docs, answer a question, or send a patch.
- **Sponsor.** Many maintainers accept donations through GitHub Sponsors,
  Open Collective or Liberapay. Look for a "Sponsor" button on their
  repositories.
- **Choose free software.** Use, recommend and build with FOSS, and share
  your own work under a free license.

Learn more at the [Free Software Foundation](https://www.fsf.org/) and the
[Open Source Initiative](https://opensource.org/).

## Folding Table Games itself

Folding Table Games is free software, licensed under the
[GNU General Public License v3.0 or later](LICENSE.md). The source code is at
<https://github.com/foldingtablegames/cards>.

## Game and rating engines


### [card_table_engine](https://github.com/abdiCobos/card_table_engine)

Texas Hold'em rules, side pots, the poker hand evaluator and the Monte Carlo poker bots. Folding Table's Hold'em table is built on it.

- License: MIT
- Package: <https://pub.dev/packages/card_table_engine>
- Repository: <https://github.com/abdiCobos/card_table_engine>

### [matchmaker](https://github.com/ricardodalarme/matchmaker)

TrueSkill, Glicko-2 and Elo rating systems. Folding Table uses its TrueSkill implementation for skill ratings and leaderboards.

- License: MIT
- Package: <https://pub.dev/packages/matchmaker>
- Repository: <https://github.com/ricardodalarme/matchmaker>

## Platform

| Project | What it is | License | Website / repository |
| --- | --- | --- | --- |
| [Flutter](https://flutter.dev/) | UI toolkit the Folding Table app is built with | BSD-3-Clause | <https://github.com/flutter/flutter> |
| [Dart](https://dart.dev/) | Language, SDK and runtime for the apps, engines and server | BSD-3-Clause | <https://github.com/dart-lang/sdk> |
| [Skia](https://skia.org/) / CanvasKit | Graphics engine Flutter uses to draw in the browser | BSD-3-Clause | <https://skia.googlesource.com/skia> |
| [Material Design Icons](https://fonts.google.com/icons) | Icons used in the app | Apache-2.0 | <https://github.com/google/material-design-icons> |

## Packages used directly


| Package | What it does | Used in | License | Repository |
| --- | --- | --- | --- | --- |
| [material_ui](https://pub.dev/packages/material_ui) | The official Flutter Material UI Library, implementing Google's Material Design design system. | App | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/material_ui> |
| [shared_preferences](https://pub.dev/packages/shared_preferences) | Flutter plugin for reading and writing simple key-value pairs. Wraps NSUserDefaults on iOS and SharedPreferences on Android. | App | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/shared_preferences/shared_preferences> |
| [http](https://pub.dev/packages/http) | A composable, multi-platform, Future-based API for HTTP requests. | App | BSD-3-Clause | <https://github.com/dart-lang/http/tree/master/pkgs/http> |
| [web_socket_channel](https://pub.dev/packages/web_socket_channel) | StreamChannel wrappers for WebSockets. Provides a cross-platform WebSocketChannel API, a cross-platform implementation of that API that… | App & Server | BSD-3-Clause | <https://github.com/dart-lang/http/tree/master/pkgs/web_socket_channel> |
| [shelf](https://pub.dev/packages/shelf) | A model for web server middleware that encourages composition and easy reuse. | Server | BSD-3-Clause | <https://github.com/dart-lang/shelf/tree/master/pkgs/shelf> |
| [shelf_router](https://pub.dev/packages/shelf_router) | A convenient request router for the shelf web-framework, with support for URL-parameters, nested routers and routers generated from… | Server | Apache-2.0 | <https://github.com/dart-lang/shelf/tree/master/pkgs/shelf_router> |
| [shelf_static](https://pub.dev/packages/shelf_static) | Static file server support for the shelf package and ecosystem. | Server | BSD-3-Clause | <https://github.com/dart-lang/shelf/tree/master/pkgs/shelf_static> |
| [shelf_web_socket](https://pub.dev/packages/shelf_web_socket) | A shelf handler that wires up a listener for every connection. | Server | BSD-3-Clause | <https://github.com/dart-lang/shelf/tree/master/pkgs/shelf_web_socket> |
| [crypto](https://pub.dev/packages/crypto) | Implementations of SHA, MD5, and HMAC cryptographic functions. | App & Server | BSD-3-Clause | <https://github.com/dart-lang/core/tree/main/pkgs/crypto> |
| [pointycastle](https://pub.dev/packages/pointycastle) | A Dart library implementing cryptographic algorithms, modeled on Bouncy Castle. Checks passkey signatures (ECDSA P-256 and RSA). | Server | MIT | <https://github.com/bcgit/pc-dart> |
| [mailer](https://pub.dev/packages/mailer) | Compose and send emails from Dart. Sends optional account recovery links over SMTP. | Server | MIT | <https://github.com/dart-mailer/mailer> |
| [qr_flutter](https://pub.dev/packages/qr_flutter) | QR code rendering as a Flutter widget. Shows the code for linking another device. | App | BSD-3-Clause | <https://github.com/theyakka/qr.flutter> |
| [url_launcher](https://pub.dev/packages/url_launcher) | Flutter plugin for launching a URL. Opens outside links in the browser. | App | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/url_launcher/url_launcher> |
| [flutter_svg](https://pub.dev/packages/flutter_svg) | An SVG rendering and widget library for Flutter. Draws the logo and header icons. | App | MIT | <https://github.com/flutter/packages/tree/main/third_party/packages/flutter_svg> |
| [test](https://pub.dev/packages/test) | A full featured library for writing and running Dart tests across platforms. | Server | BSD-3-Clause | <https://github.com/dart-lang/test/tree/master/pkgs/test> |
| [lints](https://pub.dev/packages/lints) | Official Dart lint rules. Defines the 'core' and 'recommended' set of lints suggested by the Dart team. | App & Server | BSD-3-Clause | <https://github.com/dart-lang/core/tree/main/pkgs/lints> |
| [flutter_lints](https://pub.dev/packages/flutter_lints) | Recommended lints for Flutter apps, packages, and plugins to encourage good coding practices. | App | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/flutter_lints> |

## Packages used indirectly

These packages come in as dependencies of the packages above.

| Package | License | Repository |
| --- | --- | --- |
| [_fe_analyzer_shared](https://pub.dev/packages/_fe_analyzer_shared) | BSD-3-Clause | <https://github.com/dart-lang/sdk/tree/main/pkg/_fe_analyzer_shared> |
| [analyzer](https://pub.dev/packages/analyzer) | BSD-3-Clause | <https://github.com/dart-lang/sdk/tree/main/pkg/analyzer> |
| [args](https://pub.dev/packages/args) | BSD-3-Clause | <https://github.com/dart-lang/core/tree/main/pkgs/args> |
| [async](https://pub.dev/packages/async) | BSD-3-Clause | <https://github.com/dart-lang/core/tree/main/pkgs/async> |
| [boolean_selector](https://pub.dev/packages/boolean_selector) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/boolean_selector> |
| [characters](https://pub.dev/packages/characters) | BSD-3-Clause | <https://github.com/dart-lang/core/tree/main/pkgs/characters> |
| [cli_config](https://pub.dev/packages/cli_config) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/cli_config> |
| [cli_util](https://pub.dev/packages/cli_util) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/cli_util> |
| [clock](https://pub.dev/packages/clock) | Apache-2.0 | <https://github.com/dart-lang/tools/tree/main/pkgs/clock> |
| [code_assets](https://pub.dev/packages/code_assets) | BSD-3-Clause | <https://github.com/dart-lang/native/tree/main/pkgs/code_assets> |
| [collection](https://pub.dev/packages/collection) | BSD-3-Clause | <https://github.com/dart-lang/core/tree/main/pkgs/collection> |
| [convert](https://pub.dev/packages/convert) | BSD-3-Clause | <https://github.com/dart-lang/core/tree/main/pkgs/convert> |
| [coverage](https://pub.dev/packages/coverage) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/coverage> |
| [cupertino_icons](https://pub.dev/packages/cupertino_icons) | MIT | <https://github.com/flutter/packages/tree/main/third_party/packages/cupertino_icons> |
| [cupertino_ui](https://pub.dev/packages/cupertino_ui) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/cupertino_ui> |
| [fake_async](https://pub.dev/packages/fake_async) | Apache-2.0 | <https://github.com/dart-lang/test/tree/master/pkgs/fake_async> |
| [ffi](https://pub.dev/packages/ffi) | BSD-3-Clause | <https://github.com/dart-lang/native/tree/main/pkgs/ffi> |
| [file](https://pub.dev/packages/file) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/file> |
| [frontend_server_client](https://pub.dev/packages/frontend_server_client) | BSD-3-Clause | <https://github.com/dart-lang/sdk/tree/main/pkg/frontend_server_client> |
| [glob](https://pub.dev/packages/glob) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/glob> |
| [hooks](https://pub.dev/packages/hooks) | BSD-3-Clause | <https://github.com/dart-lang/native/tree/main/pkgs/hooks> |
| [http_methods](https://pub.dev/packages/http_methods) | Apache-2.0 | <https://github.com/google/dart-neats.git> |
| [http_multi_server](https://pub.dev/packages/http_multi_server) | BSD-3-Clause | <https://github.com/dart-lang/http/tree/master/pkgs/http_multi_server> |
| [http_parser](https://pub.dev/packages/http_parser) | BSD-3-Clause | <https://github.com/dart-lang/http/tree/master/pkgs/http_parser> |
| [intl](https://pub.dev/packages/intl) | BSD-3-Clause | <https://github.com/dart-lang/i18n/tree/main/pkgs/intl> |
| [io](https://pub.dev/packages/io) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/io> |
| [jni](https://pub.dev/packages/jni) | BSD-3-Clause | <https://github.com/dart-lang/native/tree/main/pkgs/jni> |
| [jni_util](https://pub.dev/packages/jni_util) | BSD-3-Clause | <https://github.com/dart-lang/native/tree/main/pkgs/jni_util> |
| [leak_tracker](https://pub.dev/packages/leak_tracker) | BSD-3-Clause | <https://github.com/dart-lang/leak_tracker/tree/main/pkgs/leak_tracker> |
| [leak_tracker_flutter_testing](https://pub.dev/packages/leak_tracker_flutter_testing) | BSD-3-Clause | <https://github.com/dart-lang/leak_tracker/tree/main/pkgs/leak_tracker_flutter_testing> |
| [leak_tracker_testing](https://pub.dev/packages/leak_tracker_testing) | BSD-3-Clause | <https://github.com/dart-lang/leak_tracker/tree/main/pkgs/leak_tracker_testing> |
| [listen](https://pub.dev/packages/listen) | BSD-3-Clause | <https://github.com/flutter/core-packages/tree/main/packages/listen> |
| [logging](https://pub.dev/packages/logging) | BSD-3-Clause | <https://github.com/dart-lang/core/tree/main/pkgs/logging> |
| [matcher](https://pub.dev/packages/matcher) | BSD-3-Clause | <https://github.com/dart-lang/test/tree/master/pkgs/matcher> |
| [material_color_utilities](https://pub.dev/packages/material_color_utilities) | Apache-2.0 | <https://github.com/material-foundation/material-color-utilities/tree/main/dart> |
| [meta](https://pub.dev/packages/meta) | BSD-3-Clause | <https://github.com/dart-lang/sdk/tree/main/pkg/meta> |
| [mime](https://pub.dev/packages/mime) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/mime> |
| [objective_c](https://pub.dev/packages/objective_c) | BSD-3-Clause | <https://github.com/dart-lang/native/tree/main/pkgs/objective_c> |
| [package_config](https://pub.dev/packages/package_config) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/package_config> |
| [path](https://pub.dev/packages/path) | BSD-3-Clause | <https://github.com/dart-lang/core/tree/main/pkgs/path> |
| [path_parsing](https://pub.dev/packages/path_parsing) | MIT | <https://github.com/flutter/packages/tree/main/third_party/packages/path_parsing> |
| [path_provider_linux](https://pub.dev/packages/path_provider_linux) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/path_provider/path_provider_linux> |
| [path_provider_platform_interface](https://pub.dev/packages/path_provider_platform_interface) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/path_provider/path_provider_platform_interface> |
| [path_provider_windows](https://pub.dev/packages/path_provider_windows) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/path_provider/path_provider_windows> |
| [petitparser](https://pub.dev/packages/petitparser) | MIT | <https://github.com/petitparser/dart-petitparser> |
| [platform](https://pub.dev/packages/platform) | BSD-3-Clause | <https://github.com/dart-lang/core/tree/main/pkgs/platform> |
| [plugin_platform_interface](https://pub.dev/packages/plugin_platform_interface) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/plugin_platform_interface> |
| [pool](https://pub.dev/packages/pool) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/pool> |
| [pub_semver](https://pub.dev/packages/pub_semver) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/pub_semver> |
| [qr](https://pub.dev/packages/qr) | BSD-3-Clause | <https://github.com/kevmoo/qr.dart> |
| [record_use](https://pub.dev/packages/record_use) | BSD-3-Clause | <https://github.com/dart-lang/native/tree/main/pkgs/record_use> |
| [shared_preferences_android](https://pub.dev/packages/shared_preferences_android) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/shared_preferences/shared_preferences_android> |
| [shared_preferences_foundation](https://pub.dev/packages/shared_preferences_foundation) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/shared_preferences/shared_preferences_foundation> |
| [shared_preferences_linux](https://pub.dev/packages/shared_preferences_linux) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/shared_preferences/shared_preferences_linux> |
| [shared_preferences_platform_interface](https://pub.dev/packages/shared_preferences_platform_interface) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/shared_preferences/shared_preferences_platform_interface> |
| [shared_preferences_web](https://pub.dev/packages/shared_preferences_web) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/shared_preferences/shared_preferences_web> |
| [shared_preferences_windows](https://pub.dev/packages/shared_preferences_windows) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/shared_preferences/shared_preferences_windows> |
| [shelf_packages_handler](https://pub.dev/packages/shelf_packages_handler) | BSD-3-Clause | <https://github.com/dart-lang/shelf/tree/master/pkgs/shelf_packages_handler> |
| [source_map_stack_trace](https://pub.dev/packages/source_map_stack_trace) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/source_map_stack_trace> |
| [source_maps](https://pub.dev/packages/source_maps) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/source_maps> |
| [source_span](https://pub.dev/packages/source_span) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/source_span> |
| [stack_trace](https://pub.dev/packages/stack_trace) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/stack_trace> |
| [stream_channel](https://pub.dev/packages/stream_channel) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/stream_channel> |
| [string_scanner](https://pub.dev/packages/string_scanner) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/string_scanner> |
| [term_glyph](https://pub.dev/packages/term_glyph) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/term_glyph> |
| [test_api](https://pub.dev/packages/test_api) | BSD-3-Clause | <https://github.com/dart-lang/test/tree/master/pkgs/test_api> |
| [test_core](https://pub.dev/packages/test_core) | BSD-3-Clause | <https://github.com/dart-lang/test/tree/master/pkgs/test_core> |
| [typed_data](https://pub.dev/packages/typed_data) | BSD-3-Clause | <https://github.com/dart-lang/core/tree/main/pkgs/typed_data> |
| [url_launcher_android](https://pub.dev/packages/url_launcher_android) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/url_launcher/url_launcher_android> |
| [url_launcher_ios](https://pub.dev/packages/url_launcher_ios) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/url_launcher/url_launcher_ios> |
| [url_launcher_linux](https://pub.dev/packages/url_launcher_linux) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/url_launcher/url_launcher_linux> |
| [url_launcher_macos](https://pub.dev/packages/url_launcher_macos) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/url_launcher/url_launcher_macos> |
| [url_launcher_platform_interface](https://pub.dev/packages/url_launcher_platform_interface) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/url_launcher/url_launcher_platform_interface> |
| [url_launcher_web](https://pub.dev/packages/url_launcher_web) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/url_launcher/url_launcher_web> |
| [url_launcher_windows](https://pub.dev/packages/url_launcher_windows) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/url_launcher/url_launcher_windows> |
| [vector_graphics](https://pub.dev/packages/vector_graphics) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/vector_graphics> |
| [vector_graphics_codec](https://pub.dev/packages/vector_graphics_codec) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/vector_graphics_codec> |
| [vector_graphics_compiler](https://pub.dev/packages/vector_graphics_compiler) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/vector_graphics_compiler> |
| [vector_math](https://pub.dev/packages/vector_math) | BSD-3-Clause | <https://github.com/flutter/core-packages/tree/main/packages/vector_math> |
| [vm_service](https://pub.dev/packages/vm_service) | BSD-3-Clause | <https://github.com/dart-lang/sdk/tree/main/pkg/vm_service> |
| [watcher](https://pub.dev/packages/watcher) | BSD-3-Clause | <https://github.com/dart-lang/tools/tree/main/pkgs/watcher> |
| [web](https://pub.dev/packages/web) | BSD-3-Clause | <https://github.com/dart-lang/web> |
| [web_socket](https://pub.dev/packages/web_socket) | BSD-3-Clause | <https://github.com/dart-lang/http/tree/master/pkgs/web_socket> |
| [webkit_inspection_protocol](https://pub.dev/packages/webkit_inspection_protocol) | BSD-3-Clause | <https://github.com/google/webkit_inspection_protocol.dart> |
| [xdg_directories](https://pub.dev/packages/xdg_directories) | BSD-3-Clause | <https://github.com/flutter/packages/tree/main/packages/xdg_directories> |
| [xml](https://pub.dev/packages/xml) | MIT | <https://github.com/renggli/dart-xml> |
| [yaml](https://pub.dev/packages/yaml) | MIT | <https://github.com/dart-lang/tools/tree/main/pkgs/yaml> |

## Android app

The Android app adds these libraries through the Flutter plugins above. All
of them are free software; none comes from Google Play services or Firebase,
which keeps the F-Droid build (`--flavor fdroid`) free of closed code.

| Project | What it is | License | Website / repository |
| --- | --- | --- | --- |
| [Flutter Android embedding](https://github.com/flutter/flutter/tree/master/engine/src/flutter/shell/platform/android) | Runs the Flutter app inside an Android activity | BSD-3-Clause | <https://github.com/flutter/flutter> |
| [AndroidX](https://developer.android.com/jetpack/androidx) (core, annotation, browser, datastore, preference) | Android support libraries used by `url_launcher` and `shared_preferences` | Apache-2.0 | <https://android.googlesource.com/platform/frameworks/support> |
| [Kotlin standard library](https://kotlinlang.org/) | Runtime for the Kotlin code in the Android plugins | Apache-2.0 | <https://github.com/JetBrains/kotlin> |
| [Android Gradle Plugin](https://developer.android.com/build) and [Gradle](https://gradle.org/) | Build the Android app | Apache-2.0 | <https://github.com/gradle/gradle> |

## Hosting, build and deployment tools

| Project | What it is | License | Website / repository |
| --- | --- | --- | --- |
| [Caddy](https://caddyserver.com/) | Web server with automatic HTTPS, used in `deploy/` | Apache-2.0 | <https://github.com/caddyserver/caddy> |
| [Docker official Dart image](https://hub.docker.com/_/dart) | Builds the server in the `Dockerfile` | BSD-3-Clause | <https://github.com/dart-lang/dart-docker> |
| [Flutter](https://flutter.dev/) | Builds the web app in the `Dockerfile` | BSD-3-Clause | <https://github.com/flutter/flutter> |
| [Debian](https://www.debian.org/) | Base image for the server container | Various free licenses ([DFSG](https://www.debian.org/social_contract#guidelines)) | <https://salsa.debian.org/> |
| [subosito/flutter-action](https://github.com/subosito/flutter-action) | Installs Flutter in GitHub Actions | MIT | <https://github.com/subosito/flutter-action> |
| [actions/setup-java](https://github.com/actions/setup-java) | Installs Java for the Android build in GitHub Actions | MIT | <https://github.com/actions/setup-java> |
| [actions/checkout](https://github.com/actions/checkout), [upload-pages-artifact](https://github.com/actions/upload-pages-artifact), [deploy-pages](https://github.com/actions/deploy-pages) | Build and publish the site with GitHub Actions | MIT | <https://github.com/actions> |

## Brand fonts and tools

The app's text is set in Inter and Inter Tight, bundled in `app/assets/fonts/`
(and `assets/brand/fonts/`) under the SIL Open Font License; see the
`OFL-*.txt` files beside them. Card suits come from a four-glyph subset of
Noto Sans Symbols 2. The scripts in `assets/brand/source/` use the tools
below to regenerate the brand assets.

| Project | What it is | License | Website / repository |
| --- | --- | --- | --- |
| [Inter and Inter Tight](https://rsms.me/inter/) | Typefaces of the app, logo and brand sheet, by Rasmus Andersson | SIL Open Font License 1.1 | <https://github.com/rsms/inter> |
| [Noto Sans Symbols 2](https://fonts.google.com/noto/specimen/Noto+Sans+Symbols+2) | Card suit symbols (♠ ♥ ♦ ♣ subset) in the app | SIL Open Font License 1.1 | <https://github.com/notofonts/symbols> |
| [Fontsource](https://fontsource.org/) | npm packages the bundled Inter font files come from | MIT (fonts keep their own license) | <https://github.com/fontsource/fontsource> |
| [fontTools](https://fonttools.readthedocs.io/) | Reads font outlines to turn logo text into paths, and subsets the suit font | MIT | <https://github.com/fonttools/fonttools> |
| [uharfbuzz](https://github.com/harfbuzz/uharfbuzz) / [HarfBuzz](https://harfbuzz.github.io/) | Text shaping (kerning, spacing) for the logo | Apache-2.0 / MIT | <https://github.com/harfbuzz/harfbuzz> |
| [resvg](https://github.com/linebender/resvg) via [resvg-py](https://github.com/baseplate-admin/resvg-py) | Renders the SVGs to PNG icons | Apache-2.0 or MIT / MIT | <https://github.com/linebender/resvg> |
| [Pillow](https://python-pillow.org/) | Writes PNG and ICO icon files | MIT-CMU | <https://github.com/python-pillow/Pillow> |

## Notes

- License information for packages comes from their listings on
  [pub.dev](https://pub.dev/). The full license text of every package
  compiled into the app is also shown in the app under **About → View
  licenses**.
- All of these licenses (BSD-3-Clause, MIT, Apache-2.0 and SIL OFL 1.1) are
  compatible with the GNU GPL v3.
- TrueSkill is a trademark of Microsoft. Folding Table Games uses the open-source
  implementation in the `matchmaker` package.
- Spotted a missing or incorrect credit? Please open an issue or a pull
  request.
