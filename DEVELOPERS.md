# Developing Folding Table Cards

This file is for people working on the code. What the game is, the games
on offer and how online play works for players are in the [README](README.md).
Rules, the player guide and the developer docs are at
[foldingtable.games](https://foldingtable.games).

## Naming

The app is called **Folding Table**. Package names, environment variables
and Docker service names use `ftg`. Until v0.3.0 the server still reads the
old `CARDHOUSE_*` variables and data file, and the app moves players' saved
`cardhouse.*` settings to `ftg.*`, so servers and players carry over.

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
betting, side pots, showdowns, the hand evaluator and its Monte Carlo hand
strength estimate. How computer players bet comes from our own
`PokerBrain` (`packages/ftg_games/lib/src/poker_brain.dart`), steered by a
`PlayStyle` per seat (`play_style.dart`): nine attributes from 0 to 1 in six
categories, read from a `.conf` file the server keeps in
`DATA_DIR/play-styles.conf` (see
[Self-hosting](https://docs.foldingtable.cards/self-hosting.html)). A new
poker variant only has to work out its hand strength and fill in a
`PokerSpot` to get the same styles. Development and release-candidate
copies of the app show a **Computer play styles** editor on the game's setup
screen for trying styles out (#96).
Ratings use TrueSkill from [`matchmaker`](https://pub.dev/packages/matchmaker)
(MIT), which handles one-on-one, free-for-all and partnership games alike.

How online play, names, ratings and accounts work for players is described
under [Playing](README.md#playing) in the README.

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

The image carries its version: the Dockerfile passes `VERSION` to the app and
server, and the candidate's tag and commit (build args `FTG_BUILD` and
`FTG_COMMIT`, set by the deploy workflows) to the app. The About screen shows
them, and `/api/health` reports the server's. Development builds and copies on
`rc.`, `beta.`, `dev.` or `staging.` hosts or localhost also show the build in
a small label in the bottom-left corner; production, which runs the promoted
candidate image unchanged, does not.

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
