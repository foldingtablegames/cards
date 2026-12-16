/// Runs computer-vs-computer matches, for tests and tuning.
library;

import 'dart:math';

import '../engine/engine.dart';
import 'computer_player.dart';

/// Plays one full match between [players] (seat 0 and seat 1) and returns
/// the finished match.
GinMatch simulateMatch(
  List<ComputerPlayer> players, {
  GameRules rules = GameRules.standard,
  Random? random,
  int maxHands = 500,
}) {
  final rng = random ?? Random();
  final match = GinMatch(
    rules: rules,
    random: rng,
    firstDealer: rng.nextInt(2),
  );
  for (var hands = 0; hands < maxHands; hands++) {
    final h = match.currentHand;
    var moves = 0;
    while (!h.isFinished) {
      players[h.currentPlayer].playTurn(h, h.currentPlayer);
      if (++moves > 1000) throw StateError('Hand did not finish');
    }
    if (!match.nextHand()) return match;
  }
  throw StateError('Match did not finish');
}
