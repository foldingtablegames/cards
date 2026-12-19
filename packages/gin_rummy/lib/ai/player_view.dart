/// What one player is allowed to know about a hand in progress.
library;

import '../engine/engine.dart';

/// A read-only snapshot of a hand from one player's seat. It contains only
/// information that player could see at the table, so a computer player
/// cannot cheat by looking at the opponent's cards or the stock.
class PlayerView {
  final int seat;
  final GameRules rules;
  final HandPhase phase;
  final List<Card> hand;
  final List<Card> discardPile;
  final int stockCount;
  final int knockLimit;
  final bool canDrawDiscard;
  final bool canDrawStock;
  final bool canDeclareBigGin;
  final List<Card> legalDiscards;

  /// Cards the opponent took from the discard pile and still holds.
  final List<Card> opponentKnownCards;

  /// Every card the opponent has discarded this hand.
  final List<Card> opponentDiscards;

  /// Every card this player has discarded this hand.
  final List<Card> ownDiscards;

  final int turnsTaken;

  /// Builds a view from its parts, e.g. from the shared table's view data.
  const PlayerView({
    required this.seat,
    required this.rules,
    required this.phase,
    required this.hand,
    required this.discardPile,
    required this.stockCount,
    required this.knockLimit,
    required this.canDrawDiscard,
    required this.canDrawStock,
    required this.canDeclareBigGin,
    required this.legalDiscards,
    required this.opponentKnownCards,
    required this.opponentDiscards,
    required this.ownDiscards,
    required this.turnsTaken,
  });

  factory PlayerView.of(GinHand h, int seat) {
    final mine = h.currentPlayer == seat;
    return PlayerView(
      seat: seat,
      rules: h.rules,
      phase: h.phase,
      hand: h.hand(seat),
      discardPile: h.discardPile,
      stockCount: h.stockCount,
      knockLimit: h.knockLimit,
      canDrawDiscard: mine && h.canDrawDiscard,
      canDrawStock: mine && h.canDrawStock,
      canDeclareBigGin: mine && h.canDeclareBigGin,
      legalDiscards: mine ? h.legalDiscards() : const [],
      opponentKnownCards: List.unmodifiable(h.pickedUpBy[1 - seat]),
      opponentDiscards: List.unmodifiable(h.discardedBy[1 - seat]),
      ownDiscards: List.unmodifiable(h.discardedBy[seat]),
      turnsTaken: h.turnsTaken,
    );
  }

  Card? get topDiscard => discardPile.isEmpty ? null : discardPile.last;

  /// Cards this player has not seen: not in hand, not in the discard pile,
  /// and not known to be in the opponent's hand. These are in the stock or
  /// the opponent's hand.
  List<Card> get unseenCards {
    final seen = {...hand, ...discardPile, ...opponentKnownCards};
    return fullDeck().where((c) => !seen.contains(c)).toList();
  }
}
