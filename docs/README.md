# docs.foldingtable.cards

All Folding Table documentation lives on the Folding Table Games site,
**[foldingtable.games](https://foldingtable.games)**:

- the [player guide](https://foldingtable.games/guide/) and the
  [rules of every game](https://foldingtable.games/games/), for players;
- the [developer docs](https://foldingtable.games/developers/), for
  architecture, development setup, self-hosting, CapRover, releases and the
  roadmap.

Their source is the [`site/` folder of foldingtablegames/.github](https://github.com/foldingtablegames/.github/tree/main/site).
Edit the docs there, not here.

This folder only keeps the old address working. `node build.mjs` writes a
redirect page for each page docs.foldingtable.cards used to have
(`index.html`, `self-hosting.html`, `caprover.html`) and a `404.html` for
every other address, each pointing at its new page on foldingtable.games.
The [Docs site workflow](../.github/workflows/docs.yml) builds and publishes
them to GitHub Pages on every push to `main`; the custom domain is set in the
repository's Pages settings.

Internal plans and design notes stay in [`../plans/`](../plans/) and are not
published. Two Android developer notes also live here until they move to the
developer docs: [`android-development.md`](android-development.md) (Windows 11
setup script, emulators, running and building the Android app, release
signing) and [`fdroid.md`](fdroid.md) (the F-Droid build flavor, checking a
build, the store listing files and the fdroiddata recipe).
