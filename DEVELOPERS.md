# Developing Folding Table Cards

The developer documentation lives with the rest of the docs at
**[foldingtable.games/developers](https://foldingtable.games/developers/)**:

| Page | What it covers |
| --- | --- |
| [Architecture](https://foldingtable.games/developers/overview.html) | How the engines, server and app fit together, the `CardGame` interface, naming |
| [Development setup](https://foldingtable.games/developers/getting-started.html) | Requirements, tests, running the server and app, the checks CI runs |
| [Adding a game](https://foldingtable.games/developers/adding-a-game.html) | Writing a `CardGame` and a `Bot`, registering it |
| [Themes](https://foldingtable.games/developers/themes.html) | Decks, tables and avatars, and how to make your own |
| [Server API](https://foldingtable.games/developers/server-api.html) | The room server's JSON endpoints and WebSocket messages |
| [Self-hosting](https://foldingtable.games/developers/self-hosting.html) and [CapRover](https://foldingtable.games/developers/caprover.html) | Running your own server |
| [Contributing](https://foldingtable.games/developers/contributing.html) | Issues, pull requests, licensing and the brand |
| [Branches and releases](https://foldingtable.games/developers/releases.html) | Staging branches, release candidates, the rc site and releases |
| [Roadmap](https://foldingtable.games/developers/roadmap.html) | What's done and what comes next |

To change those pages, edit the Markdown in the
[`site/` folder of foldingtablegames/.github](https://github.com/foldingtablegames/.github/tree/main/site/src/content/developers).

## Before you open a pull request

Open pull requests against the open `staging/vX.Y.Z` branch, **not `main`**.
[Branches and releases](https://foldingtable.games/developers/releases.html)
explains why.

## Quick commands

Needs Flutter (stable).

```sh
git clone https://github.com/foldingtablegames/cards.git
```

```sh
# Engines and server
(cd packages/ftg_games && dart test)
(cd packages/ftg_ui && flutter test)
(cd packages/gin_rummy && dart test)
(cd server && dart test)
(cd server && dart run bin/server.dart)        # http://localhost:8080

# App (talks to localhost:8080 in development)
cd app && flutter run -d chrome
```

The server can also serve the built web app, so one process (or the
`Dockerfile`) is a complete deployment:

```sh
cd app && flutter build web
cd ../server && WEB_ROOT=../app/build/web dart run bin/server.dart
```

Android: on Windows 11, `tool\windows\setup-android.ps1` installs Flutter,
the Android SDK and an emulator; then `tool\windows\android.ps1 run`. See
[docs/android-development.md](docs/android-development.md), and
[docs/fdroid.md](docs/fdroid.md) for the F-Droid build.
