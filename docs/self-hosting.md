---
title: Self-hosting
summary: Run the Folding Table room server and web app on your own machine with Docker Compose and Caddy.
order: 2
---

# Hosting Folding Table yourself

One container runs the game server and serves the web app; Caddy in front
of it handles HTTPS (Let's Encrypt) and WebSockets. Everything players need
is on one address, e.g. `https://cards.example.com`.

On a CapRover server, use [Deploying with CapRover](caprover.html) instead —
a one-click app template and notes on CI deployment.

## With a public IP and port forwarding

1. Point a DNS record (`cards.example.com`) at your public IP.
2. Forward ports 80 and 443 on your router to this machine.
3. On the machine (Docker with Compose v2):

   ```sh
   git clone https://github.com/foldingtablegames/cards.git
   cd cards/deploy
   cp .env.example .env   # then set CARDHOUSE_DOMAIN
   docker compose up -d --build
   ```

4. Open `https://cards.example.com`. `https://cards.example.com/api/health`
   should answer `{"ok":true,...}`.

Update with `git pull && docker compose up -d --build`.

## Without opening ports (Cloudflare Tunnel or Tailscale Funnel)

If you'd rather not forward ports, skip Caddy and let a tunnel provide HTTPS:

```sh
docker compose -f compose.tunnel.yaml up -d --build
```

Then point the tunnel at `http://localhost:8080`. Both Cloudflare Tunnel and
Tailscale Funnel pass WebSockets through. (The two setups use separate data
volumes, so pick one.)

## The web app

The image serves the built web app itself, so the one address is all
players need — there is no separate static site to host. To point the app
at a server other than its own origin (for example when developing the app
locally), build it with
`--dart-define=CARDHOUSE_SERVER=https://your-server.example.com`; the
server allows requests from other origins.

## Data and backups

Usernames, ratings and high scores live in one file,
`/data/cardhouse.json`, in the `cardhouse-data` volume. Back it up with:

```sh
docker compose cp cardhouse:/data/cardhouse.json ./cardhouse-backup.json
```

Games in progress are kept in memory, so restarting the server ends any
open tables (ratings already earned are saved).

## Optional accounts (passkeys)

Passkeys work out of the box over HTTPS. On a public server, pin the passkey
domain so passkeys stay valid and other origins are refused:

```sh
CARDHOUSE_RP_ID=cards.example.com
```

Recovery emails are off unless you set SMTP and the app's address
(`CARDHOUSE_APP_URL`, `CARDHOUSE_SMTP_HOST`, `_PORT`, `_USER`, `_PASS`,
`_FROM`). Back up `DATA_DIR/secret.key` with the data: it keys the email
hashes. See [accounts.md](https://github.com/foldingtablegames/cards/blob/main/plans/accounts.md) and
[PRIVACY.md](https://github.com/foldingtablegames/cards/blob/main/PRIVACY.md); if you run a public server, publish your own
privacy policy.
