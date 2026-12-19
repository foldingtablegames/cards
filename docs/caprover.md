---
title: Deploying with CapRover
summary: Run Folding Table on a CapRover server — one-click template or CI-built image.
order: 3
---

# CapRover deployment

Two ways to run Folding Table on [CapRover](https://caprover.com):

## One-Click App

[`one-click-app.yml`](https://github.com/foldingtablegames/cards/blob/main/deploy/caprover/one-click-app.yml)
is a CapRover v5 one-click template.
Deploy it from the dashboard (Apps → One-Click Apps → Deploy) or with the CLI.
It pulls the prebuilt image `ghcr.io/foldingtablegames/cards` (`latest` is
the newest release, published by the release workflows), so nothing is
compiled on the CapRover server. CapRover variables set sensible defaults
(app name, image tag, container port) that can be changed at deploy time.

After deploying, enable **WebSocket support** and **HTTPS (force HTTPS)** in
the app's settings — the room server uses WebSockets for live tables.

WebSocket support matters doubly for this app: CapRover's nginx then puts
`Connection: upgrade` on every request, which makes Dart's HTTP layer
deliver empty request bodies (every POST fails with a 500). That is why the
image runs Caddy on the container's HTTP port in front of the game server
(see
[`deploy/Caddyfile.container`](https://github.com/foldingtablegames/cards/blob/main/deploy/Caddyfile.container)): Caddy drops the bogus hop-by-hop header
on ordinary requests and passes real WebSocket upgrades through. Leave
WebSocket support ON and keep the container HTTP port at 8080.

## Environment variables

An empty **Environment Variables** list in CapRover's App Configs is
normal: the image bakes in everything the server needs to run, and
CapRover only lists values you add yourself. Check what the running
container actually has with `docker exec $(docker ps -qf name=srv-captain--foldingtable) env`.

Built into the image (don't add these):

| Variable | Value | Note |
| --- | --- | --- |
| `PORT` | `8081` | Game server port behind Caddy. **Never set it to 8080**: Caddy holds 8080, and the server then fails to start. |
| `DATA_DIR` | `/data` | Map `/data` as a persistent directory, or ratings and names are lost on every deploy. |
| `WEB_ROOT` | `/app/web` | The built web app. |

Add in App Configs → Environment Variables (Bulk Edit takes `KEY=value`
lines), then **Save & Update**:

| Variable | Example | When |
| --- | --- | --- |
| `FTG_RP_ID` | `foldingtable.cards` | Before optional accounts go live. Passkeys are tied to this domain for good. |
| `FTG_APP_URL` | `https://foldingtable.cards` | Only with SMTP, for emailed sign-in links. |
| `FTG_SMTP_HOST`, `_PORT`, `_USER`, `_PASS`, `_FROM` | | Optional recovery emails; off unless host and app URL are set. |
| `FTG_SECRET` | | Optional. Without it a key is made once in `/data/secret.key`; back that file up. |

These were named `CARDHOUSE_*` before v0.2.0. Until v0.3.0 the server still
reads an old name when the `FTG_*` one is unset, and logs a warning asking
you to rename it.

Deploys from the GitHub Actions workflow only swap the image, so they keep
these settings. See [accounts.md](https://github.com/foldingtablegames/cards/blob/main/plans/accounts.md).

## Registry access

The GHCR package must be public, or add GHCR credentials under
Cluster → Registry, so CapRover can pull the image.

## App with Git source deploy

The repo root
[`captain-definition`](https://github.com/foldingtablegames/cards/blob/main/captain-definition)
tells CapRover to build the Dockerfile from source. Point the app at this
repository and branch, and the build runs on the CapRover server — needs
enough RAM for the Flutter web build. The GitHub Actions workflows are
preferred: they build the image on GitHub's runners and deploy it with an
app deployment token, so nothing is compiled on the server.
[`deploy-rc.yml`](https://github.com/foldingtablegames/cards/blob/main/.github/workflows/deploy-rc.yml)
deploys release candidates to the rc app, and
[`deploy-production.yml`](https://github.com/foldingtablegames/cards/blob/main/.github/workflows/deploy-production.yml)
deploys each release to production (see
[Branches and releases](https://foldingtable.games/developers/releases.html)).
