/// Computer opponents.
library;

import 'dart:math';

import '../engine/engine.dart';
import 'easy_player.dart';
import 'hard_player.dart';
import 'player_view.dart';

enum Difficulty { easy, hard }

/// A computer opponent. Given what it can see, it picks its next move.
abstract class ComputerPlayer {
  const ComputerPlayer();

  factory ComputerPlayer.forDifficulty(Difficulty d, {Random? random}) =>
      switch (d) {
        Difficulty.easy => EasyPlayer(random: random),
        Difficulty.hard => HardPlayer(random: random),
      };

  Difficulty get difficulty;

  /// Chooses a legal move for the current phase. Only called when it is
  /// this player's turn.
  Move chooseMove(PlayerView view);

  /// Convenience: builds the view for [seat], chooses and applies a move.
  Move playTurn(GinHand hand, int seat) {
    final move = chooseMove(PlayerView.of(hand, seat));
    move.applyTo(hand, seat);
    return move;
  }
}

/// Best discard by plain deadwood: the legal discard that leaves the least
/// deadwood, breaking ties by throwing the higher card.
(Card, int) bestDiscardByDeadwood(PlayerView v) {
  Card? best;
  var bestDw = 1 << 30;
  for (final c in v.legalDiscards) {
    final dw = deadwoodValue(v.hand.where((x) => x != c).toList(), v.rules);
    if (dw < bestDw || (dw == bestDw && best != null && c.value > best.value)) {
      best = c;
      bestDw = dw;
    }
  }
  return (best!, bestDw);
}

/// Least deadwood achievable after adding [card] to [hand] and discarding
/// the best card (never [card] itself when [pickupRule] is set).
int deadwoodWithCard(List<Card> hand, Card card, GameRules rules) {
  final eleven = [...hand, card];
  var best = 1 << 30;
  for (final d in eleven) {
    if (d == card && rules.noImmediateDiscardOfPickup) continue;
    final dw = deadwoodValue(eleven.where((x) => x != d).toList(), rules);
    if (dw < best) best = dw;
  }
  return best;
}

/// True if [card] would be part of a meld in the best arrangement of
/// [hand] plus [card].
bool formsMeld(List<Card> hand, Card card, GameRules rules) => analyzeHand([
  ...hand,
  card,
], rules).melds.any((m) => m.cards.contains(card));
