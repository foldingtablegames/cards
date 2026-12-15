# Gin Rummy

A two-player Gin Rummy game built with Flutter, for the browser first and
Android/iOS later.

Development build: https://silverxnoise.github.io/gin-rummy/

## Plan

1. **Rules engine** (done): pure Dart in `lib/engine/`, with unit tests.
2. **Computer opponent**: easy and hard levels behind one interface.
3. **Browser UI**: new-game screen with house-rule toggles, game table,
   hand and match scoring.
4. **Online play**: invite links via a small backend, then mobile builds.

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

## Development

```sh
flutter pub get
flutter test
flutter run -d chrome
```

Every push to `main` runs the tests and deploys the web build to GitHub
Pages.
