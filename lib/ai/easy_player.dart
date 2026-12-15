import 'dart:math';

import '../engine/engine.dart';
import 'computer_player.dart';
import 'player_view.dart';

/// A beginner opponent. It takes the discard only when it lowers its
/// deadwood, throws its worst card, knocks at the first chance, and
/// sometimes makes a careless discard.
class EasyPlayer extends ComputerPlayer {
  final Random _random;

  /// Chance of discarding a random deadwood card instead of the best one.
  final double carelessness;

  EasyPlayer({Random? random, this.carelessness = 0.25})
    : _random = random ?? Random();

  @override
  Difficulty get difficulty => Difficulty.easy;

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
        if (v.canDeclareBigGin) return const DeclareBigGin();
        var (card, dw) = bestDiscardByDeadwood(v);
        if (dw <= v.knockLimit) return Knock(card);
        if (_random.nextDouble() < carelessness) {
          final dead = analyzeHand(
            v.hand,
            v.rules,
          ).deadwood.where(v.legalDiscards.contains).toList();
          if (dead.isNotEmpty) card = dead[_random.nextInt(dead.length)];
        }
        return Discard(card);
      case HandPhase.finished:
        throw StateError('Hand is finished');
    }
  }

  bool _wantsTop(PlayerView v) {
    final top = v.topDiscard;
    if (top == null) return false;
    return formsMeld(v.hand, top, v.rules) &&
        deadwoodWithCard(v.hand, top, v.rules) < deadwoodValue(v.hand, v.rules);
  }
}
