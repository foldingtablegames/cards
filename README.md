# Cardhouse

Classic card games in the browser, alone against the computer or online
with friends. No accounts: pick a username if you want your scores and
skill rating on the leaderboards.

## Games

| Game | Status | Players | Online | Rated as |
| --- | --- | --- | --- | --- |
| Gin Rummy | Playable (own app, submodule) | 2 | Planned | Individual |
| Crazy Eights | Playable | 2–7 | Yes | Individual |
| Texas Hold'em | Playable | 2–9 | Yes | Individual |
| Hearts | Playable | 4 | Yes | Individual |
| Old Maid | Playable | 2–6 | Yes | Individual |
| Go Fish | Playable | 2–6 | Yes | Individual |
| Spades | Planned | 4 | | Teams |
| Bridge | Planned | 4 | | Teams |
| Euchre | Planned | 4 | | Teams |
| Canasta | Planned | 2–4 | | Teams |
| Rummy | Planned | 2–6 | | Individual |
| Cribbage | Planned | 2–4 | | Individual |
| Solitaire (Klondike, FreeCell, Spider…) | Planned | 1 | | High score |

## How it fits together

```
gin-rummy/                 Gin Rummy (git submodule, developed separately)
packages/cardhouse_core/   Shared deck, CardGame interface, TableView, bots
packages/cardhouse_games/  Rules engines + computer players for each game
server/                    Room server: tables, quick match, names, ratings
app/                       Flutter app (web first): lobby and shared table
```

**One interface for every game.** Each game implements `CardGame`
(`packages/cardhouse_core/lib/src/game.dart`): who is to act, the legal
moves as string ids, `play(seat, moveId)`, and a `TableView` of what one
seat may see. Because of that, the same engine runs on your device against
computer players and on the server for online tables, and one table screen
draws every game. Computer players only ever see a `TableView`, so they
can't peek at hidden cards.

**Shared assets.** Every game uses the same 52-card deck (`Card`, ids and
codes compatible with Gin Rummy's engine) and the same card art
(`app/lib/ui/cards.dart`, matching Gin Rummy's look).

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
secret token (shown as a recovery code to move to another device). Quick
match pairs players of similar rating, widening the search the longer you
wait, and every quick-match game is rated. Leaderboards show a cautious
TrueSkill estimate (μ − 3σ) scaled so new players start at 1000. Solo
games will post to high-score tables instead.

## Development

Needs Flutter (stable). Clone with submodules:

```sh
git clone --recurse-submodules https://github.com/silverXnoise/cardhouse.git
```

```sh
# Engines and server
(cd packages/cardhouse_games && dart test)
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

GitHub Pages hosts the app for single-player play. For online play, host
the server yourself with Docker Compose and Caddy (see
[`deploy/README.md`](deploy/README.md)); then optionally set the repository
variable `CARDHOUSE_SERVER` so the Pages site uses it too.

## Adding a game

1. Write the rules in `packages/cardhouse_games/lib/src/<game>.dart` as a
   `CardGame`, plus a `Bot`. Expose moves through `MoveOption`s tied to a
   card in hand, a pile, or a button.
2. Register it in `registry.dart` and set its catalog entry to `playable`.
3. The playout tests in `test/playout_test.dart` pick it up automatically.
4. Most games need no UI code. Games with special layouts (Solitaire,
   Cribbage's board) get a custom widget keyed on `TableView.gameId`.

## Roadmap

1. **Hosting** the room server on your own machine (`deploy/`), so online play works.
2. **Trick-taking family**: pull Hearts' trick logic into a shared base,
   then Spades, Euchre and Bridge (partnerships are already rated as teams).
3. **Rummy family**: Rummy and Canasta, sharing meld logic with Gin Rummy.
4. **Gin Rummy online**: once its engine is a plain Dart package, wrap it in
   `CardGame` so it uses the same rooms, quick match and ratings.
5. **Poker variants** on `card_table_engine`: Five-Card Draw, Omaha,
   Seven-Card Stud.
6. **Cribbage** and **Solitaire** (Klondike, FreeCell, Spider) with their
   own table layouts and high scores.
7. **Tournaments**: knockout and Swiss brackets built on rooms and ratings.

## License

Cardhouse is free software: you can redistribute it and/or modify it under
the terms of the [GNU General Public License](LICENSE.md) as published by the
Free Software Foundation, either version 3 of the License, or (at your
option) any later version.

Cardhouse is built on many open-source projects. See [CREDITS.md](CREDITS.md)
for the full list, and please consider supporting them.
