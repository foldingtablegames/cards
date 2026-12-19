import 'dart:math';

import 'package:card_table_engine/card_table_engine.dart' as cte;
import 'package:ftg_core/ftg_core.dart';

import 'play_style.dart';

/// What a computer player knows at its turn in a poker hand: never anyone
/// else's cards. Shared by every poker-style game, so a new variant only has
/// to fill this in and work out its own [equity].
class PokerSpot {
  /// Chance of winning at a showdown, from 0 to 1 (ties count as a share).
  final double equity;

  /// Community cards showing: 0 before the flop, then 3, 4 and 5.
  final int boardCards;

  bool get preflop => boardCards == 0;
  bool get river => boardCards >= 5;

  final int toCall;
  final int pot;
  final int chips;
  final int bigBlind;

  /// Players still in the hand, not counting this one.
  final int opponents;

  const PokerSpot({
    required this.equity,
    required this.boardCards,
    required this.toCall,
    required this.pot,
    required this.chips,
    required this.bigBlind,
    required this.opponents,
  });
}

enum PokerAction { fold, call, raise }

/// What a computer player does. [raiseBy] is added on top of the amount to
/// call, like `TexasHoldemTable.raise`; [allIn] puts every chip in.
class PokerDecision {
  final PokerAction action;
  final int raiseBy;
  final bool allIn;

  /// The hand strength the player believed it had, after its level's noise.
  final double equity;

  const PokerDecision(
    this.action, {
    this.raiseBy = 0,
    this.allIn = false,
    this.equity = 0,
  });

  @override
  String toString() =>
      '${action.name}${allIn
          ? ' all-in'
          : action == PokerAction.raise
          ? ' +$raiseBy'
          : ''}';
}

/// Poker decisions from hand strength, pot odds, a [PlayStyle] and a level.
///
/// The level sets how well the player reads its hand (Easy misjudges it);
/// the style moves the thresholds for betting, calling and bluffing. Some
/// rules hold for every style, so no style plays foolishly:
/// - it never folds when it could check for free;
/// - it always plays a very strong hand for value on the river, and never
///   slow-plays into three or more opponents;
/// - it never calls when the price is far worse than its chance of winning,
///   however much it likes catching bluffs;
/// - it only bluffs when one or two players are left after the flop, or to
///   steal small pots, and never shoves its stack in on a pure bluff unless
///   the bet would commit most of its stack anyway and it likes risk.
class PokerBrain {
  final BotLevel level;
  final Random random;

  const PokerBrain(this.level, this.random);

  /// How far an Easy or Normal player misjudges its hand.
  double get _noise => switch (level) {
    BotLevel.easy => 0.14,
    BotLevel.normal => 0.05,
    BotLevel.hard => 0.0,
  };

  /// Monte Carlo samples for [estimateEquity] at this level.
  int get iterations => switch (level) {
    BotLevel.easy => 120,
    BotLevel.normal => 260,
    BotLevel.hard => 450,
  };

  /// Hold'em hand strength against [opponents] random hands, from the
  /// `card_table_engine` evaluator.
  double estimateEquity(
    List<cte.PlayingCard> hole,
    List<cte.PlayingCard> board,
    int opponents,
  ) => cte.PokerBotBrain(
    random: random,
  ).estimateEquity(hole, board, max(1, opponents), iterations: iterations);

  PokerDecision decide(PokerSpot s, PlayStyle p) {
    final easy = level == BotLevel.easy;
    final opp = max(1, s.opponents);
    // Unpredictable players misread their spot a little more, both ways.
    final wobble = 0.03 + 0.07 * p.unpredictability;
    final equity =
        (s.equity +
                (random.nextDouble() * 2 - 1) * _noise +
                (random.nextDouble() * 2 - 1) * wobble * p.unpredictability)
            .clamp(0.0, 1.0);

    // A "good" hand needs less equity with more opponents (a fair share is
    // 1/(n+1)). Tighter players need more to play, and more to call.
    final fair = 1 / (opp + 1);
    final strong = fair + (1 - fair) * (0.42 + 0.18 * p.tightness);
    final playable = fair * (0.75 + 0.7 * p.tightness);
    final monster = max(0.85, min(0.95, strong + 0.15));

    final potAfterCall = s.pot + s.toCall;
    final potOdds = s.toCall <= 0 ? 0.0 : s.toCall / potAfterCall;
    final canRaise = s.chips > s.toCall;
    final roll = random.nextDouble();

    // Risk: share of the stack a call puts in, and how much more equity a
    // careful player wants before risking that much.
    final commit = s.chips <= 0 ? 1.0 : min(1.0, s.toCall / s.chips);
    final comfort = 0.2 + 0.65 * p.riskTolerance;
    final riskPremium =
        max(0.0, commit - comfort) * (0.05 + 0.3 * (1 - p.riskTolerance));

    PokerDecision call() => PokerDecision(PokerAction.call, equity: equity);
    PokerDecision fold() => s.toCall <= 0
        ? call()
        : PokerDecision(PokerAction.fold, equity: equity);

    PokerDecision raise(double potFraction, {bool bluff = false}) {
      if (!canRaise) return call();
      final maxBy = s.chips - s.toCall;
      var by = max(s.bigBlind, (potAfterCall * potFraction).round());
      final unit = max(1, s.bigBlind ~/ 2);
      by = (by / unit).round() * unit;
      // Shove when the bet would commit most of the stack anyway (sooner
      // for players who like risk), or with a monster in a small pot.
      final shoveAt = 0.85 - 0.35 * p.riskTolerance;
      final commits = by >= maxBy * shoveAt;
      if (commits || (!bluff && equity > monster && maxBy <= potAfterCall)) {
        // A pure bluff never puts the whole stack in unless the bet was
        // going to commit it anyway and the player likes risk.
        if (bluff && !(commits && p.riskTolerance > 0.6)) {
          by = min(by, max(s.bigBlind, maxBy ~/ 3));
        } else {
          return PokerDecision(
            PokerAction.raise,
            raiseBy: maxBy,
            allIn: true,
            equity: equity,
          );
        }
      }
      by = by.clamp(1, maxBy);
      return PokerDecision(
        PokerAction.raise,
        raiseBy: by,
        allIn: by >= maxBy,
        equity: equity,
      );
    }

    // Bet sizing: a third of the pot to a bit over the pot, bigger with a
    // strong hand.
    final sizing = 0.33 + 0.67 * p.betSize + (equity >= strong ? 0.15 : 0);
    final bluffSpot = !s.preflop && opp <= 2;
    final bluffChance = p.bluff * (bluffSpot ? 0.5 : 0.12) * (easy ? 0.5 : 1);
    final drawing =
        !s.preflop && !s.river && equity >= playable && equity < strong;
    final semiBluffChance = drawing ? p.semiBluff * 0.4 : 0.0;
    // Slow playing: only on the flop or turn, only against one or two.
    final trap =
        equity >= strong + 0.1 &&
        !s.preflop &&
        !s.river &&
        opp <= 2 &&
        random.nextDouble() < 0.6 * p.slowPlay;

    if (s.toCall <= 0) {
      // Nobody has bet: bet strong hands, sometimes bluff, otherwise check.
      if (equity >= strong && !trap && roll < 0.45 + 0.5 * p.aggression) {
        return raise(sizing);
      }
      // A very strong hand on the river is always bet.
      if (s.river && equity >= monster) return raise(sizing);
      if (equity >= playable && roll < semiBluffChance + 0.2 * p.aggression) {
        return raise(sizing * 0.75);
      }
      if (equity < playable && roll < bluffChance) {
        return raise(0.4 + 0.3 * p.betSize, bluff: true);
      }
      return call(); // check
    }

    // Facing a bet.
    final cheap = s.toCall <= max(s.bigBlind, (s.pot * 0.08).round());
    if (equity >= strong + 0.1 && !trap && roll < 0.35 + 0.55 * p.aggression) {
      return raise(sizing);
    }
    // Catching bluffs: lower the price a middling hand will call, most of
    // all on the river where the bluffs are.
    final catchWeight = s.river ? 0.2 : 0.1;
    final margin =
        0.02 +
        0.08 * p.tightness -
        catchWeight * (p.bluffCatching - 0.5) -
        (easy ? 0.05 : 0) +
        riskPremium;
    // Never call when the price is far worse than the chance of winning.
    final need = max(potOdds * 0.75, potOdds + margin);
    if (equity >= need || (cheap && equity >= playable * (0.4 + 0.5 * p.tightness))) {
      if (drawing && roll < semiBluffChance * 0.6) return raise(sizing * 0.8);
      return call();
    }
    if (roll < bluffChance * 0.6) return raise(0.6, bluff: true); // steal
    // Easy players call too often ("calling stations").
    if (easy && roll < 0.2 && equity >= potOdds * 0.6) return call();
    return fold();
  }
}

/// Seat-by-seat play styles for one table: a [PlayStyleBook]'s rotation,
/// with any seats a player tweaked in the setup screen on top.
class SeatStyles {
  final PlayStyleBook book;
  final Map<int, PlayStyle> overrides;

  const SeatStyles(this.book, [this.overrides = const {}]);

  PlayStyle forSeat(int seat) => overrides[seat] ?? book.forSeat(seat);
}
