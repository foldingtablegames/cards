import 'dart:math';

import 'package:ftg_core/ftg_core.dart';

import 'blackjack.dart';
import 'bridge.dart';
import 'canasta.dart';
import 'crazy_eights.dart';
import 'cribbage.dart';
import 'euchre.dart';
import 'gin_rummy.dart';
import 'go_fish.dart';
import 'hearts.dart';
import 'kings_corner.dart';
import 'meld.dart';
import 'oh_hell.dart';
import 'old_maid.dart';
import 'pinochle.dart';
import 'play_style.dart';
import 'poker_brain.dart';
import 'solitaire.dart';
import 'spades.dart';
import 'texas_holdem.dart';
import 'whist.dart';

/// Ties a catalog entry to its rules engine and computer players.
class GameDefinition {
  final GameInfo info;
  final CardGame Function(List<String> names, Random random) create;
  final Bot Function(BotLevel level, int seat) bot;

  /// Builds a game with a host's house rules, for games that have any
  /// (Gin Rummy). Options are plain JSON so they can cross the network.
  final CardGame Function(
    List<String> names,
    Random random,
    Map<String, Object?> options,
  )?
  configure;

  /// Makes a computer player with a given play style, for games whose
  /// computer players take one (poker, #96). Null for other games.
  final Bot Function(BotLevel level, PlayStyle style)? styledBot;

  /// Short names for the house rules in [configure]'s options that differ
  /// from standard, to show players before they sit down.
  final List<String> Function(Map<String, Object?> options)? describeOptions;

  const GameDefinition({
    required this.info,
    required this.create,
    required this.bot,
    this.configure,
    this.describeOptions,
    this.styledBot,
  });

  String get id => info.id;

  /// True if this game's computer players take a [PlayStyle].
  bool get usesPlayStyles => styledBot != null;

  /// The computer player for [seat]: with its style from [styles] when this
  /// game uses play styles and [styles] is given, otherwise the default.
  Bot botFor(BotLevel level, int seat, {SeatStyles? styles}) =>
      styledBot != null && styles != null
      ? styledBot!(level, styles.forSeat(seat))
      : bot(level, seat);

  /// True if this game takes house rules.
  bool get hasOptions => configure != null;

  /// Starts a game, with [options] if given and this game takes any.
  CardGame start(
    List<String> names,
    Random random, {
    Map<String, Object?>? options,
  }) => options != null && options.isNotEmpty && configure != null
      ? configure!(names, random, options)
      : create(names, random);
}

/// Games that run on the shared engine, by id.
final Map<String, GameDefinition> gameRegistry = {
  for (final d in [
    GameDefinition(
      info: gameInfo('gin-rummy'),
      create: (n, r) => GinRummy(n, random: r),
      configure: GinRummy.fromOptions,
      describeOptions: describeGinOptions,
      bot: (l, _) => GinRummyBot(l),
    ),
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
      info: gameInfo('spades'),
      create: (n, r) => Spades(n, random: r),
      bot: (l, _) => SpadesBot(l),
    ),
    GameDefinition(
      info: gameInfo('oh-hell'),
      create: (n, r) => OhHell(n, random: r),
      bot: (l, _) => OhHellBot(l),
    ),
    GameDefinition(
      info: gameInfo('whist'),
      create: (n, r) => Whist(n, random: r),
      bot: (l, _) => WhistBot(l),
    ),
    GameDefinition(
      info: gameInfo('euchre'),
      create: (n, r) => Euchre(n, random: r),
      bot: (l, _) => EuchreBot(l),
    ),
    GameDefinition(
      info: gameInfo('bridge'),
      create: (n, r) => Bridge(n, random: r),
      bot: (l, _) => BridgeBot(l),
    ),
    GameDefinition(
      info: gameInfo('pinochle'),
      create: (n, r) => Pinochle(n, random: r),
      bot: (l, _) => PinochleBot(l),
    ),
    GameDefinition(
      info: gameInfo('rummy'),
      create: (n, r) => Rummy(n, random: r),
      bot: (l, _) => RummyBot(l),
    ),
    GameDefinition(
      info: gameInfo('rummy-500'),
      create: (n, r) => Rummy500(n, random: r),
      bot: (l, _) => RummyBot(l),
    ),
    GameDefinition(
      info: gameInfo('canasta'),
      create: (n, r) => Canasta(n, random: r),
      bot: (l, _) => CanastaBot(l),
    ),
    GameDefinition(
      info: gameInfo('cribbage'),
      create: (n, r) => Cribbage(n, random: r),
      bot: (l, _) => CribbageBot(l),
    ),
    GameDefinition(
      info: gameInfo('kings-corner'),
      create: (n, r) => KingsCorner(n, random: r),
      bot: (l, _) => KingsCornerBot(l),
    ),
    GameDefinition(
      info: gameInfo('blackjack'),
      create: (n, r) => Blackjack(n, random: r),
      bot: (l, _) => BlackjackBot(l),
    ),
    GameDefinition(
      info: gameInfo('texas-holdem'),
      create: (n, r) => TexasHoldem(n, random: r),
      bot: (l, s) => TexasHoldemBot(l, PlayStyleBook.builtIn.forSeat(s)),
      styledBot: TexasHoldemBot.new,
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
    GameDefinition(
      info: gameInfo('yukon'),
      create: (n, r) => Yukon(n, random: r),
      bot: (_, _) => const SolitaireBot(),
    ),
    GameDefinition(
      info: gameInfo('pyramid'),
      create: (n, r) => Pyramid(n, random: r),
      bot: (_, _) => const SolitaireBot(),
    ),
    GameDefinition(
      info: gameInfo('golf-solitaire'),
      create: (n, r) => Golf(n, random: r),
      bot: (_, _) => const SolitaireBot(),
    ),
  ])
    d.id: d,
};
