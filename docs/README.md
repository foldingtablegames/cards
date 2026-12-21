# Folding Table documentation

This folder holds the **public-facing documentation** for Folding Table
(the game), published as a website at
[docs.foldingtable.cards](https://docs.foldingtable.cards).

| Path | What it is |
| --- | --- |
| `index.md` | What Folding Table is, the games, how the codebase fits together |
| `self-hosting.md` | Run the room server and web app yourself (Docker Compose + Caddy) |
| `caprover.md` | Deploy on a CapRover server (one-click template, CI deployment) |
| `android-development.md` | Windows 11 setup script, emulators, running and building the Android app, release signing |
| `fdroid.md` | The F-Droid build flavor, checking a build, the store listing files and the fdroiddata recipe |
| `build.mjs` | Renders the markdown into a static site in `_site/` |

## What belongs here

Only documentation you would hand to a player or someone hosting or
contributing to the project. **Internal material does not belong here** —
plans and design notes live in [`../plans/`](../plans/), and they are not
published to the docs site.

Rules pages, the player guide and the developer docs are not duplicated
here: they live in the
[website repository](https://github.com/foldingtablegames/website) and are
served from [foldingtable.games](https://foldingtable.games).

## How the site is built

`node build.mjs` renders every markdown file in this folder (except
`README.md`) into `_site/`, using the same stylesheet, fonts and icons as
the Folding Table Games website — pass its checkout with `--assets`:

```sh
npm ci --prefix ../website          # the builder imports marked from there
node build.mjs --assets ../website/src/assets
npx serve _site
```

The [Docs site workflow](../.github/workflows/docs.yml) runs the same build
on every push to `main` and deploys `_site/` to GitHub Pages. It reads the
version from [`../VERSION`](../VERSION), which the release workflow tags on
the same merge — so the published docs always show the current release.

The custom domain is set once in the repository's Pages settings
(`docs.foldingtable.cards`); DNS points the name at GitHub Pages.
