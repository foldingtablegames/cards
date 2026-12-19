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

The app is called **Folding Table**. Package names, environment variables
and Docker service names use `ftg`. Until v0.3.0 the server still reads the
old `CARDHOUSE_*` variables and data file, and the app moves players' saved
`cardhouse.*` settings to `ftg.*`, so servers and players carry over.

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

## How it fits together

```
packages/ftg_core/   Shared deck, CardGame interface, TableView, bots
packages/ftg_games/  Rules engines + computer players for each game
packages/ftg_ui/     Theme system (decks, tables, avatars) + card widgets
packages/gin_rummy/        Gin Rummy's rules engine and computer players (used by ftg_games)
server/                    Room server: tables, quick match, names, ratings
app/                       Flutter app (web first): lobby and shared table
```

**One interface for every game.** Each game implements `CardGame`
(`packages/ftg_core/lib/src/game.dart`): who is to act, the legal
moves as string ids, `play(seat, moveId)`, and a `TableView` of what one
seat may see. Because of that, the same engine runs on your device against
computer players and on the server for online tables, and one table screen
draws every game. Computer players only ever see a `TableView`, so they
can't peek at hidden cards.

**Shared assets.** Every game uses the same 52-card deck (`Card`, ids and
codes compatible with Gin Rummy's engine) and the same card art
(`packages/ftg_ui/lib/cards.dart`), drawn in the player's chosen
theme.

**Themes.** Card faces, card backs, the table and player avatars are
themeable (`packages/ftg_ui/`, shared by every game's screens). The
default is the Folding Table theme, and
players can switch decks (including one with the Folding Table logo on the
back), tables and avatars under **Cards and table**. See
[Themes](https://foldingtable.games/developers/themes.html)
in the developer docs to make your own.

**Open-source engines where the rules are deep.** Texas Hold'em uses
[`card_table_engine`](https://pub.dev/packages/card_table_engine) (MIT) for
betting, side pots, showdowns, the hand evaluator and its Monte Carlo bots.
Ratings use TrueSkill from [`matchmaker`](https://pub.dev/packages/matchmaker)
(MIT), which handles one-on-one, free-for-all and partnership games alike.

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

## Development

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

GitHub Pages hosts only the documentation now — the game runs from its own
server at [foldingtable.cards](https://foldingtable.cards). For online play
on your own machine, host the server yourself with Docker Compose and Caddy
(see [Self-hosting](https://docs.foldingtable.cards/self-hosting.html)) or
CapRover (see [Deploying with CapRover](https://docs.foldingtable.cards/caprover.html)).

Android: on Windows 11, `tool\windows\setup-android.ps1` installs Flutter,
the Android SDK and an emulator; then `tool\windows\android.ps1 run`. See
[docs/android-development.md](docs/android-development.md).

## Releases and deployment

Development happens on one staging branch per version, `staging/vX.Y.Z`.
**Open pull requests against the open staging branch, not `main`.**
Release candidates are tags on that branch: `vX.Y.Z-rc0` for the first
staging build, then `-rc1` to `-rc9` for beta builds. Each candidate tag
deploys to [rc.foldingtable.cards](https://rc.foldingtable.cards) (the
[Deploy release candidate](.github/workflows/deploy-rc.yml) workflow;
back-to-back tags are batched into one deploy). Only an approved candidate
merges into `main`, where the [Release](.github/workflows/release.yml)
workflow tags it `vX.Y.Z`, deploys it to
[foldingtable.cards](https://foldingtable.cards) (the
[Deploy production](.github/workflows/deploy-production.yml) workflow, which
promotes the tested candidate's image), and opens the next staging branch.
The version
lives in [`VERSION`](VERSION). The full rules are in
[Branches and releases](https://foldingtable.games/developers/releases.html).

| Ref | Image tags | CapRover app (environment) | URL |
| --- | --- | --- | --- |
| `vX.Y.Z-rcN` tags | `rc`, `vX.Y.Z-rcN` | rc app (`staging`) | https://rc.foldingtable.cards |
| `vX.Y.Z` releases | `latest`, `prod`, `vX.Y.Z` | `foldingtable` (`production`) | https://foldingtable.cards |

## Adding a game

1. Write the rules in `packages/ftg_games/lib/src/<game>.dart` as a
   `CardGame`, plus a `Bot`. Expose moves through `MoveOption`s tied to a
   card in hand, a pile, or a button.
2. Register it in `registry.dart` and set its catalog entry to `playable`.
3. The playout tests in `test/playout_test.dart` pick it up automatically.
4. Most games need no UI code. Games with special layouts get their own
   widget: Solitaire games extend `SolitaireGame` and are drawn by
   `app/lib/ui/solitaire_board.dart` (picked when `view.extra['solitaire']`
   is true); Cribbage's board will work the same way.

## Roadmap

1. **Hosting** the room server on your own machine (`deploy/`), so online play works.
2. **Trick-taking family**: done (Spades, Bridge, Euchre, Oh Hell, Whist,
   Pinochle on a shared `TrickGame` base). Hearts could move onto it too.
3. **Rummy family**: done (Rummy, Rummy 500 on a shared tap-to-select
   meld base; Canasta and Kings Corner stand alone). Canasta uses two decks
   with 2s as the only wild cards, since the shared assets have no jokers.
4. **Gin Rummy online**: done. Its engine (`packages/gin_rummy`) runs on
   `CardGame`, so it uses the same table, rooms, quick match and ratings.
   House rules apply to games against the computer and hosted tables.
5. **Poker variants** on `card_table_engine`: Five-Card Draw, Omaha,
   Seven-Card Stud.
6. **More Solitaire variants** (Pyramid, Golf solitaire, Yukon). Cribbage is
   done, with a pegging board drawn above the table.
7. **New games, first wave**: Blackjack (done), Golf (6-card).
8. **New games, second wave**: Cheat (I Doubt It).
   Also Deuces (Big Two, a shedding game where 2s rank highest), Deuces with
   European rules, and Acey Deucey (In-Between, bet on whether the next card
   falls between two face-up cards).
9. **Tournaments**: knockout and Swiss brackets built on rooms and ratings.
10. **Speed (Spit)** *(lower priority, bigger job)*: a real-time game with its
    own fast mechanics (simultaneous play, no turns), so it needs server-side
    timing and conflict handling rather than the turn-based engine.

## License

Folding Table Games is free software: you can redistribute it and/or modify it under
the terms of the [GNU General Public License](LICENSE.md) as published by the
Free Software Foundation, either version 3 of the License, or (at your
option) any later version.

Folding Table Games is built on many open-source projects. See [CREDITS.md](CREDITS.md)
for the full list, and please consider supporting them.
