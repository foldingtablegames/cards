import 'dart:math';

import '../engine/engine.dart';
import 'computer_player.dart';
import 'player_view.dart';

/// A stronger opponent. It remembers what the other player picked up and
/// threw away, avoids feeding their melds, keeps cards with more ways to
/// improve, and picks its moment to knock.
class HardPlayer extends ComputerPlayer {
  final Random _random;

  HardPlayer({Random? random}) : _random = random ?? Random();

  @override
  Difficulty get difficulty => Difficulty.hard;

  @override
  Move chooseMove(PlayerView v) {
    switch (v.phase) {
      case HandPhase.upcardOffer:
        return _wantsTop(v) ? const TakeUpcard() : const PassUpcard();
      case HandPhase.draw:
        return v.canDrawDiscard && _wantsTop(v)
            ? const DrawDiscard()
            : const DrawStock();
      case HandPhase.discard:
        return _discardOrKnock(v);
      case HandPhase.finished:
        throw StateError('Hand is finished');
    }
  }

  bool _wantsTop(PlayerView v) {
    final top = v.topDiscard;
    if (top == null) return false;
    final now = deadwoodValue(v.hand, v.rules);
    final after = deadwoodWithCard(v.hand, top, v.rules);
    if (after >= now) return false;
    // Always take a card that lets us knock or go gin right away.
    if (after <= v.knockLimit) return true;
    return formsMeld(v.hand, top, v.rules);
  }

  Move _discardOrKnock(PlayerView v) {
    if (v.canDeclareBigGin) return const DeclareBigGin();

    final unseen = v.unseenCards;
    Card? best;
    var bestScore = double.infinity;
    var bestDw = 0;
    for (final d in v.legalDiscards) {
      final rest = v.hand.where((c) => c != d).toList();
      final dw = deadwoodValue(rest, v.rules);
      final score =
          dw -
          _improvementWeight(v) * _expectedImprovement(rest, dw, unseen, v) +
          _danger(d, v) +
          _random.nextDouble() * 0.01; // break exact ties randomly
      if (score < bestScore) {
        bestScore = score;
        best = d;
        bestDw = dw;
      }
    }
    // Knocking is judged on the discard with the least deadwood.
    final (knockCard, knockDw) = bestDiscardByDeadwood(v);
    if (knockDw <= v.knockLimit && _shouldKnock(v, knockDw)) {
      return Knock(knockCard);
    }
    assert(bestDw >= 0);
    return Discard(best!);
  }

  bool _shouldKnock(PlayerView v, int deadwood) {
    if (deadwood == 0) return true;
    final myTurns = (v.turnsTaken + 1) ~/ 2;
    // Early on the opponent is unlikely to be ready to undercut. Later,
    // only knock with low deadwood or when the stock is nearly gone.
    return myTurns <= 7 || deadwood <= 4 || v.stockCount <= 8;
  }

  double _improvementWeight(PlayerView v) {
    final drawsLeft = (v.stockCount - v.rules.deadHandStockSize) / 2;
    return (drawsLeft * 0.25).clamp(0.3, 2.0);
  }

  /// Average deadwood reduction from drawing one unseen card.
  double _expectedImprovement(
    List<Card> rest,
    int dw,
    List<Card> unseen,
    PlayerView v,
  ) {
    if (unseen.isEmpty || dw == 0) return 0;
    var total = 0;
    for (final u in unseen) {
      final a = analyzeHand([...rest, u], v.rules);
      if (a.deadwood.isEmpty) {
        total += dw;
        continue;
      }
      final worst = a.deadwood.map((c) => c.value).reduce(max);
      final after = a.deadwoodValue - worst;
      if (after < dw) total += dw - after;
    }
    return total / unseen.length;
  }

  /// Extra cost of handing [card] to the opponent.
  double _danger(Card card, PlayerView v) {
    var danger = 0.0;
    for (final k in v.opponentKnownCards) {
      if (k.rank == card.rank) danger += 6;
      if (k.suit == card.suit && (k.rank - card.rank).abs() <= 2) danger += 5;
    }
    for (final k in v.opponentDiscards) {
      if (k.rank == card.rank) danger -= 2;
      if (k.suit == card.suit && (k.rank - card.rank).abs() == 1) danger -= 1;
    }
    // A card nobody can meld with any more is completely safe.
    if (_isDead(card, v)) danger -= 3;
    final late = v.stockCount < 16 ? 1.5 : 1.0;
    return danger * late;
  }

  /// True if [card] can no longer be part of any set or run for the
  /// opponent, based on cards this player can see.
  bool _isDead(Card card, PlayerView v) {
    if ((v.rules.aceHighRuns || v.rules.roundTheCorner) &&
        (card.rank <= 2 || card.rank >= 12)) {
      return false; // keep it simple near the wrap-around
    }
    final visible = {...v.hand, ...v.discardPile}..remove(card);
    final sameRankSeen = visible.where((c) => c.rank == card.rank).length;
    if (sameRankSeen < 2) return false;
    bool seen(int r) => r < 1 || r > 13 || visible.contains(Card(r, card.suit));
    final r = card.rank;
    final runPossible =
        (!seen(r - 2) && !seen(r - 1)) ||
        (!seen(r - 1) && !seen(r + 1)) ||
        (!seen(r + 1) && !seen(r + 2));
    return !runPossible;
  }
}
