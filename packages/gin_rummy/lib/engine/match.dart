/// A full match of Gin Rummy played to the target score.
library;

import 'dart:math';

import 'hand.dart';
import 'rules.dart';

/// Final totals once a match is over.
class MatchSummary {
  final int winner;

  /// Hand points plus game, box and shutout bonuses, for each player.
  final List<int> totals;
  final bool shutout;

  const MatchSummary(this.winner, this.totals, this.shutout);

  /// Margin of victory.
  int get margin => totals[winner] - totals[1 - winner];

  @override
  String toString() => 'MatchSummary(winner: $winner, totals: $totals)';
}

/// Plays hands until one player reaches [GameRules.targetScore].
class GinMatch {
  final GameRules rules;
  final Random _random;

  final List<int> scores = [0, 0];
  final List<int> handsWon = [0, 0];
  final List<HandResult> history = [];

  late GinHand _hand;
  int _dealer;

  GinMatch({
    this.rules = GameRules.standard,
    Random? random,
    int firstDealer = 0,
  }) : _random = random ?? Random(),
       _dealer = firstDealer {
    _hand = GinHand.deal(rules: rules, dealer: _dealer, random: _random);
  }

  GinHand get currentHand => _hand;
  int get dealer => _dealer;

  bool get isOver => scores.any((s) => s >= rules.targetScore);

  int? get winner => !isOver ? null : (scores[0] >= scores[1] ? 0 : 1);

  /// Records the finished current hand and deals the next one.
  /// Returns false if the match is over and no hand was dealt.
  bool nextHand() {
    final r = _hand.result;
    if (r == null) throw StateError('Current hand is not finished');
    if (history.isEmpty || !identical(history.last, r)) _record(r);
    if (isOver) return false;
    _dealer = _nextDealer(r);
    _hand = GinHand.deal(rules: rules, dealer: _dealer, random: _random);
    return true;
  }

  /// Scores the finished hand without dealing a new one.
  void recordCurrentHand() {
    final r = _hand.result;
    if (r == null) throw StateError('Current hand is not finished');
    if (history.isEmpty || !identical(history.last, r)) _record(r);
  }

  void _record(HandResult r) {
    history.add(r);
    if (r.winner != null) {
      scores[r.winner!] += r.points;
      handsWon[r.winner!]++;
    }
  }

  int _nextDealer(HandResult r) {
    if (r.winner == null) return _dealer; // dead hand: same dealer redeals
    switch (rules.dealerRotation) {
      case DealerRotation.alternate:
        return 1 - _dealer;
      case DealerRotation.winnerDeals:
        return r.winner!;
      case DealerRotation.loserDeals:
        return 1 - r.winner!;
    }
  }

  /// Final totals with bonuses. Only valid once [isOver] is true.
  MatchSummary summary() {
    final w = winner;
    if (w == null) throw StateError('Match is not over');
    final totals = [
      for (var p = 0; p < 2; p++) scores[p] + handsWon[p] * rules.boxBonus,
    ];
    totals[w] += rules.gameBonus;
    final shutout = scores[1 - w] == 0;
    if (shutout && rules.shutoutDoubles) totals[w] *= 2;
    return MatchSummary(w, totals, shutout);
  }
}
