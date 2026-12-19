# Folding Table Cards

[![CI](https://github.com/foldingtablegames/cards/actions/workflows/ci.yml/badge.svg)](https://github.com/foldingtablegames/cards/actions/workflows/ci.yml)
[![Deploy](https://github.com/foldingtablegames/cards/actions/workflows/deploy-production.yml/badge.svg)](https://github.com/foldingtablegames/cards/actions/workflows/deploy-production.yml)
[![Release](https://github.com/foldingtablegames/cards/actions/workflows/release.yml/badge.svg)](https://github.com/foldingtablegames/cards/actions/workflows/release.yml)
[![Version](https://img.shields.io/github/v/release/foldingtablegames/cards?label=version&sort=semver)](https://github.com/foldingtablegames/cards/releases)

![social-preview](assets/brand/banners/github-social-preview-1280x640.png)

Classic card games in the browser, alone against the computer or online
with friends. **No account or personal details needed to play.** Pick a
username if you want your scores and skill rating on the leaderboards, and
add an optional passkey account to keep that name on every device. Account
details are never shared with or sold to anyone: see [PRIVACY.md](PRIVACY.md).

The app is called **Folding Table**.

Documentation lives at **[docs.foldingtable.cards](https://docs.foldingtable.cards)**
— what the game is, self-hosting and CapRover deployment. Rules, the player
guide and the developer docs are at [foldingtable.games](https://foldingtable.games).

## Games

| Game | Status | Players | Online | Rated as |
| --- | --- | --- | --- | --- |
| Gin Rummy (with house rules) | Playable | 2 | Yes | Individual |
| Crazy Eights | Playable | 2–7 | Yes | Individual |
| Texas Hold'em | Playable | 2–9 | Yes | Individual |
| Blackjack (against the dealer, ten hands) | Playable | 1–7 | Yes | Individual (by chips) |
| Hearts | Playable | 4 | Yes | Individual |
| Old Maid | Playable | 2–6 | Yes | Individual |
| Go Fish | Playable | 2–6 | Yes | Individual |
| Spades | Playable | 4 | Yes | Teams |
| Bridge (Chicago scoring) | Playable | 4 | Yes | Teams |
| Euchre | Playable | 4 | Yes | Teams |
| Oh Hell | Playable | 3–7 | Yes | Individual |
| Whist | Playable | 4 | Yes | Teams |
| Pinochle (lighter partnership rules) | Playable | 4 | Yes | Teams |
| Canasta (two decks, 2s wild) | Playable | 2–4 | Yes | Teams (4 players) |
| Rummy | Playable | 2–6 | Yes | Individual |
| Rummy 500 | Playable | 2–6 | Yes | Individual |
| Kings Corner | Playable | 2–4 | Yes | Individual |
| Cribbage (with pegging board) | Playable | 2–4 | Yes | Individual (teams with 4) |
| Solitaire: Klondike (draw 1/3), FreeCell, Spider (1/2/4 suits) | Playable | 1 | | High score per variant |

## Playing

**Online play.** The server keeps the real game state and sends each player
only their own view. A host creates a table and shares its 5-letter code or
invite link (`?room=CODE`); anyone can join until the host starts, and empty
seats get computer players. This works the same for two players or nine.
Reloading the page puts you back in your seat; if you're gone for more than a
minute a computer plays for you.

**Names, ratings, leaderboards.** Claiming a username gives your browser a
secret token; the server keeps only its hash. Quick
match pairs players of similar rating, widening the search the longer you
wait, and every quick-match game is rated. Leaderboards show a cautious
TrueSkill estimate (μ − 3σ) scaled so new players start at 1000. Solo
games will post to high-score tables instead.

**Optional accounts.** A name becomes an account by adding a passkey: no
email, no password. Accounts sign in on any device with the passkey, by
scanning a QR code from a signed-in device, or with a one-time recovery
code (an emailed link too, if the server has SMTP and the player added an
address, stored only as a keyed hash). They add a rating history, an
opt-in public profile, and friends who can see each other online and invite
each other to tables. Players can download or delete everything from the
account screen. Details: [plans/accounts.md](plans/accounts.md), privacy
promises: [PRIVACY.md](PRIVACY.md).

**Themes.** Card faces, card backs, the table and player avatars are
themeable. The default is the Folding Table theme, and players can switch
decks (including one with the Folding Table logo on the back), tables and
avatars under **Cards and table**.

## Self-hosting

GitHub Pages hosts only the documentation now — the game runs from its own
server at [foldingtable.cards](https://foldingtable.cards). For online play
on your own machine, host the server yourself with Docker Compose and Caddy
(see [Self-hosting](https://docs.foldingtable.cards/self-hosting.html)) or
CapRover (see [Deploying with CapRover](https://docs.foldingtable.cards/caprover.html)).
Servers set up with the old `CARDHOUSE_*` variables keep working until
v0.3.0; see [Naming](DEVELOPERS.md#naming).

## Developers

Architecture, development setup, releases and deployment, adding a game,
and the roadmap are in [DEVELOPERS.md](DEVELOPERS.md).

## License

Folding Table Games is free software: you can redistribute it and/or modify it under
the terms of the [GNU General Public License](LICENSE.md) as published by the
Free Software Foundation, either version 3 of the License, or (at your
option) any later version.

Folding Table Games is built on many open-source projects. See [CREDITS.md](CREDITS.md)
for the full list, and please consider supporting them.
