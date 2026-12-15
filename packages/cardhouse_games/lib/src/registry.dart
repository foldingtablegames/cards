import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

import 'crazy_eights.dart';
import 'go_fish.dart';
import 'hearts.dart';
import 'old_maid.dart';
import 'solitaire.dart';
import 'texas_holdem.dart';

/// Ties a catalog entry to its rules engine and computer players.
class GameDefinition {
  final GameInfo info;
  final CardGame Function(List<String> names, Random random) create;
  final Bot Function(BotLevel level, int seat) bot;

  const GameDefinition({
    required this.info,
    required this.create,
    required this.bot,
  });

  String get id => info.id;
}

/// Games that run on the shared engine, by id.
final Map<String, GameDefinition> gameRegistry = {
  for (final d in [
    GameDefinition(
      info: gameInfo('crazy-eights'),
      create: (n, r) => CrazyEights(n, random: r),
      bot: (l, _) => CrazyEightsBot(l),
    ),
    GameDefinition(
      info: gameInfo('go-fish'),
      create: (n, r) => GoFish(n, random: r),
      bot: (l, _) => GoFishBot(l),
    ),
    GameDefinition(
      info: gameInfo('old-maid'),
      create: (n, r) => OldMaid(n, random: r),
      bot: (l, _) => const OldMaidBot(),
    ),
    GameDefinition(
      info: gameInfo('hearts'),
      create: (n, r) => Hearts(n, random: r),
      bot: (l, _) => HeartsBot(l),
    ),
    GameDefinition(
      info: gameInfo('texas-holdem'),
      create: (n, r) => TexasHoldem(n, random: r),
      bot: (l, s) => TexasHoldemBot(l, s),
    ),
    for (final draw in [1, 3])
      GameDefinition(
        info: gameInfo('klondike-$draw'),
        create: (n, r) => Klondike(n, draw: draw, random: r),
        bot: (_, _) => const SolitaireBot(),
      ),
    GameDefinition(
      info: gameInfo('freecell'),
      create: (n, r) => FreeCell(n, random: r),
      bot: (_, _) => const SolitaireBot(),
    ),
    for (final suits in [1, 2, 4])
      GameDefinition(
        info: gameInfo('spider-$suits'),
        create: (n, r) => Spider(n, suits: suits, random: r),
        bot: (_, _) => const SolitaireBot(),
      ),
  ])
    d.id: d,
};
