# Gin Rummy

Two-player Gin Rummy for Folding Table: the rules engine (`lib/engine/`)
and computer players (`lib/ai/`), in pure Dart.

`packages/cardhouse_games/lib/src/gin_rummy.dart` puts it on the shared
`CardGame` interface, so Gin Rummy is played on the same table as every
other game, locally against the computer or online (hosted tables, quick
match, ratings and leaderboards). A host's house rules travel as
`GameRules.toJson()` in the table's options; quick matches use standard
rules. The app's house-rules panel is `app/lib/ui/gin_house_rules.dart`.
The table has a **Give up** action in its app bar that ends the match, after
a confirmation, like Solitaire's.

## Rules

Standard rules by default: knock with 10 or less deadwood, 25 gin bonus,
25 undercut bonus (ties go to the defender), lay-offs allowed except against
gin, match to 100 with a 100 game bonus, 25 per hand won, and shutouts
doubled. The hand is void if the stock reaches two cards.

House rules (see `GameRules` in `lib/engine/rules.dart`):

| Option | Default |
| --- | --- |
| Knock limit | 10 |
| Oklahoma Gin (upcard sets knock limit, spade doubles) | off |
| Straight Gin (gin only) | off |
| Big Gin (11 cards melded) and its bonus | on, 31 |
| Gin / undercut bonus | 25 / 25 |
| Target score, game bonus, per-hand bonus | 100, 100, 25 |
| Shutout doubles | on |
| Lay-offs | on |
| Ace high in runs (Q-K-A) | off |
| Round the corner (K-A-2) | off |
| Can't discard the card just picked up | on |
| Dealer rotation (alternate, winner deals, loser deals) | alternate |

## Computer opponents

Both opponents see only what a player at the table could see (`PlayerView`,
rebuilt from the table view by `GinRummy.playerView`). On the table, Easy is
the easy player, Normal is the easy player without its careless discards,
and Hard is the hard player.

- **Easy** takes the discard only when it completes a meld, throws its worst
  card, knocks at the first chance, and makes a careless discard about a
  quarter of the time.
- **Hard** remembers what you pick up and throw away, avoids feeding your
  melds, keeps cards with more ways to improve, and holds off knocking late
  in a hand unless its deadwood is low. In 300 simulated matches it beat
  Easy 71% of the time (`dart run tool/ai_benchmark.dart`).

## Development

```sh
cd packages/gin_rummy
dart pub get
dart test
dart run tool/ai_benchmark.dart
```

To play it, run the Folding Table app (`app/`) and pick Gin Rummy in the
lobby.
