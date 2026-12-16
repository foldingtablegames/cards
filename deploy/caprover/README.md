# CapRover deployment

Two ways to run Folding Table on [CapRover](https://caprover.com):

## One-Click App

[`one-click-app.yml`](one-click-app.yml) is a CapRover v5 one-click template.
Deploy it from the dashboard (Apps → One-Click Apps → Deploy) or with the CLI.
It pulls the prebuilt image `ghcr.io/foldingtablegames/cards` (published by
the `Deploy to CapRover (dev)` GitHub Actions workflow), so nothing is
compiled on the CapRover server. CapRover variables set sensible defaults
(app name, image tag, container port) that can be changed at deploy time.

After deploying, enable **WebSocket support** and **HTTPS (force HTTPS)** in
the app's settings — the room server uses WebSockets for live tables.

The GHCR package must be public, or add GHCR credentials under
Cluster → Registry, so CapRover can pull the image.

## App with Git source deploy

The repo root [`captain-definition`](../../captain-definition) tells CapRover
to build the Dockerfile from source. Point the app at this repository and
branch, and the build runs on the CapRover server — needs enough RAM for the
Flutter web build. The GitHub Actions workflow
(`.github/workflows/deploy-caprover.yml`) is preferred: it builds the image
on GitHub's runners and deploys it with an app deployment token, so the
`dev-server` branch deploys on every push without a server-side build.
