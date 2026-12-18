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
It pulls the prebuilt image `ghcr.io/foldingtablegames/cards` (published by
the `Deploy to CapRover` GitHub Actions workflow, so nothing is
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

The GHCR package must be public, or add GHCR credentials under
Cluster → Registry, so CapRover can pull the image.

## App with Git source deploy

The repo root
[`captain-definition`](https://github.com/foldingtablegames/cards/blob/main/captain-definition)
tells CapRover to build the Dockerfile from source. Point the app at this
repository and branch, and the build runs on the CapRover server — needs
enough RAM for the Flutter web build. The GitHub Actions workflow
([`deploy-caprover.yml`](https://github.com/foldingtablegames/cards/blob/main/.github/workflows/deploy-caprover.yml))
is preferred: it builds the image
on GitHub's runners and deploys it with an app deployment token, so the
`dev-server` branch deploys on every push without a server-side build.
