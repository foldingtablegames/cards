---
title: Folding Table
summary: Classic card games in your browser, alone or with friends — what Folding Table is, what's in the box, and where to go next.
order: 1
---

Folding Table is a collection of classic card games that runs in your
browser. Play alone against fair computer players, or share a five-letter
code and deal in up to nine people. There are no accounts and nothing to
install: pick a name only if you want your scores and skill rating on the
leaderboards.

**[Play now at foldingtable.cards](https://foldingtable.cards/)** — the
game, the rules and the player guide live at
[foldingtable.games](https://foldingtable.games), and every line of code is
open source at
[github.com/foldingtablegames/cards](https://github.com/foldingtablegames/cards).

## The games

| Game | Status | Players | Online | Rated as |
| --- | --- | --- | --- | --- |
| Gin Rummy | Playable (own screens, [`packages/gin_rummy`](https://github.com/foldingtablegames/cards/tree/main/packages/gin_rummy)) | 2 | Planned | Individual |
| Crazy Eights | Playable | 2–7 | Yes | Individual |
| Texas Hold'em | Playable | 2–9 | Yes | Individual |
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

Rules for every game — how each is dealt, played and scored, exactly as
Folding Table plays it — are on the
[Games pages](https://foldingtable.games/games/) at foldingtable.games.

## How it fits together

```
packages/cardhouse_core/   Shared deck, CardGame interface, TableView, bots
packages/cardhouse_games/  Rules engines + computer players for each game
packages/cardhouse_ui/     Theme system (decks, tables, avatars) + card widgets
packages/gin_rummy/        Gin Rummy: its own engine, computer players and screens
server/                    Room server: tables, quick match, names, ratings
app/                       Flutter app (web first): lobby and shared table
```

**One interface for every game.** Each game implements `CardGame`
([`packages/cardhouse_core/lib/src/game.dart`](https://github.com/foldingtablegames/cards/blob/main/packages/cardhouse_core/lib/src/game.dart)):
who is to act, the legal moves as string ids, `play(seat, moveId)`, and a
`TableView` of what one seat may see. Because of that, the same engine runs
on your device against computer players and on the server for online tables,
and one table screen draws every game. Computer players only ever see a
`TableView`, so they can't peek at hidden cards.

**Shared assets.** Every game uses the same 52-card deck (`Card`, ids and
codes compatible with Gin Rummy's engine) and the same card art
(`packages/cardhouse_ui/lib/cards.dart`), drawn in the player's chosen
theme.

**Themes.** Card faces, card backs, the table and player avatars are
themeable (`packages/cardhouse_ui/`, shared by every game's screens). The
default is the Folding Table theme, and players can switch decks (including
one with the Folding Table logo on the back), tables and avatars under
**Cards and table**. See
[Themes](https://foldingtable.games/developers/themes.html) in the developer
docs to make your own.

**Open-source engines where the rules are deep.** Texas Hold'em uses
[`card_table_engine`](https://pub.dev/packages/card_table_engine) (MIT) for
betting, side pots, showdowns, the hand evaluator and its Monte Carlo bots.
Ratings use TrueSkill from
[`matchmaker`](https://pub.dev/packages/matchmaker) (MIT), which handles
one-on-one, free-for-all and partnership games alike.

**Online play.** The server keeps the real game state and sends each player
only their own view. A host creates a table and shares its 5-letter code or
invite link (`?room=CODE`); anyone can join until the host starts, and empty
seats get computer players. This works the same for two players or nine.
Reloading the page puts you back in your seat; if you're gone for more than
a minute a computer plays for you.

**Names, ratings, leaderboards.** Claiming a username gives your browser a
secret token (shown as a recovery code to move to another device). Quick
match pairs players of similar rating, widening the search the longer you
wait, and every quick-match game is rated. Leaderboards show a cautious
TrueSkill estimate (μ − 3σ) scaled so new players start at 1000. Solo games
post to high-score tables instead.

## Where to go next

| Page | What it covers |
| --- | --- |
| [Self-hosting](self-hosting.html) | Run the room server and web app yourself with Docker Compose and Caddy |
| [Deploying with CapRover](caprover.html) | One-click template and CI deployment on a CapRover server |
| [Player guide](https://foldingtable.games/guide/) | Getting started, playing online, names and ratings |
| [Developer docs](https://foldingtable.games/developers/) | Architecture, the `CardGame` interface, the server API, adding a game |
| [Roadmap](https://github.com/foldingtablegames/cards#roadmap) | What's done and what's coming next |

## License

Folding Table Games is free software under the
[GNU GPL v3.0 or later](https://foldingtable.games/license.html); see
[CREDITS.md](https://github.com/foldingtablegames/cards/blob/main/CREDITS.md)
for the open-source projects it is built on.
