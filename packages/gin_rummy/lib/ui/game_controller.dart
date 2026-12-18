import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../ai/computer_player.dart';
import '../engine/engine.dart';

/// Seats: the human is always seat 0 and the computer seat 1.
const humanSeat = 0;
const computerSeat = 1;

/// Drives a match between the human and a computer opponent, and tells the
/// UI when anything changes.
class GameController extends ChangeNotifier {
  final GameRules rules;
  final Difficulty difficulty;
  final ComputerPlayer computer;
  final GinMatch match;

  /// Pause before each computer move so the player can follow along.
  final Duration computerDelay;

  /// Short description of the last thing that happened.
  String status = '';

  /// The card the human has selected in their hand.
  Card? selected;

  /// The card the human most recently drew, for highlighting.
  Card? lastDrawn;

  /// True once the human gave the match up: the table is covered by the
  /// gave-up panel and the computer stops playing.
  bool resigned = false;

  bool _computerThinking = false;
  bool _disposed = false;

  GameController({
    required this.rules,
    required this.difficulty,
    Random? random,
    this.computerDelay = const Duration(milliseconds: 700),
  }) : computer = ComputerPlayer.forDifficulty(difficulty, random: random),
       match = GinMatch(
         rules: rules,
         random: random,
         firstDealer: (random ?? Random()).nextInt(2),
       ) {
    _onNewHand();
  }

  GinHand get hand => match.currentHand;
  bool get computerThinking => _computerThinking;
  bool get isHumanTurn =>
      !hand.isFinished && hand.currentPlayer == humanSeat && !_computerThinking;

  List<Card> get humanHand => hand.hand(humanSeat);

  /// The best meld arrangement of the human's current cards.
  HandAnalysis get humanAnalysis => analyzeHand(humanHand, rules);

  void _onNewHand() {
    selected = null;
    lastDrawn = null;
    status = hand.dealer == humanSeat
        ? 'You dealt. Computer decides on the upcard.'
        : 'Take the upcard or pass.';
    if (hand.rules.oklahoma) {
      final limit = hand.knockLimit == 0
          ? 'gin only'
          : 'knock at ${hand.knockLimit}';
      status +=
          ' Oklahoma: $limit${hand.multiplier > 1 ? ', spades double' : ''}.';
    }
    notifyListeners();
    _maybeComputerTurn();
  }

  // ---- Human actions ----

  void takeUpcard() => _human(() {
    final c = hand.topDiscard!;
    hand.takeUpcard(humanSeat);
    lastDrawn = c;
    status = 'You took $c. Now discard.';
  });

  void passUpcard() => _human(() {
    hand.passUpcard(humanSeat);
    status = 'You passed.';
  });

  void drawStock() => _human(() {
    hand.drawFromStock(humanSeat);
    lastDrawn = hand.hand(humanSeat).last;
    status = 'You drew $lastDrawn. Now discard.';
  });

  void drawDiscard() => _human(() {
    final c = hand.topDiscard!;
    hand.drawFromDiscard(humanSeat);
    lastDrawn = c;
    status = 'You took $c. Now discard.';
  });

  void select(Card? c) {
    selected = selected == c ? null : c;
    notifyListeners();
  }

  void discard(Card c) => _human(() {
    hand.discard(humanSeat, c);
    status = 'You discarded $c.';
  });

  void knock(Card c) => _human(() => hand.knock(humanSeat, c));

  void declareBigGin() => _human(() => hand.declareBigGin(humanSeat));

  bool canKnockWith(Card c) => isHumanTurn && hand.canKnockWith(c);

  /// The human gives up the match: the computer wins and no hand is
  /// scored. Only matters while a hand is still going.
  void giveUp() {
    if (hand.isFinished || match.isOver || resigned) return;
    resigned = true;
    status = 'You gave up.';
    notifyListeners();
  }

  void _human(void Function() action) {
    if (!isHumanTurn) return;
    try {
      action();
    } on IllegalMoveError catch (e) {
      status = e.message;
      notifyListeners();
      return;
    }
    if (hand.phase != HandPhase.discard) {
      selected = null;
      lastDrawn = null;
    }
    _afterMove();
  }

  // ---- Computer ----

  Future<void> _maybeComputerTurn() async {
    if (_computerThinking) return;
    while (!_disposed &&
        !resigned &&
        !hand.isFinished &&
        hand.currentPlayer == computerSeat) {
      _computerThinking = true;
      notifyListeners();
      await Future<void>.delayed(computerDelay);
      if (_disposed || resigned) return;
      final top = hand.topDiscard;
      final move = computer.playTurn(hand, computerSeat);
      status = switch (move) {
        TakeUpcard() => 'Computer took the upcard $top.',
        PassUpcard() => 'Computer passed on the upcard.',
        DrawStock() => 'Computer drew from the stock.',
        DrawDiscard() => 'Computer took $top from the discard pile.',
        Discard(:final card) => 'Computer discarded $card. Your turn.',
        Knock() => '',
        DeclareBigGin() => '',
      };
      _computerThinking = false;
      _afterMove(fromComputer: true);
    }
  }

  void _afterMove({bool fromComputer = false}) {
    if (hand.isFinished) {
      match.recordCurrentHand();
      status = describeResult(hand.result!);
      notifyListeners();
      return;
    }
    if (hand.phase == HandPhase.draw && hand.currentPlayer == humanSeat) {
      if (!status.contains('Your turn')) status += ' Your turn to draw.';
    }
    notifyListeners();
    if (!fromComputer) _maybeComputerTurn();
  }

  /// Deals the next hand. Returns false if the match is over.
  bool nextHand() {
    if (!hand.isFinished || match.isOver) return false;
    match.nextHand();
    _onNewHand();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

String seatName(int? seat) => seat == humanSeat ? 'You' : 'Computer';

/// One-line summary of how a hand ended.
String describeResult(HandResult r) {
  final w = seatName(r.winner);
  final k = seatName(r.knocker);
  return switch (r.ending) {
    HandEnding.deadHand => 'Dead hand: the stock ran out. No score.',
    HandEnding.gin =>
      '$k went gin! $w score${r.winner == humanSeat ? '' : 's'} ${r.points}.',
    HandEnding.bigGin =>
      '$k got Big Gin! $w score${r.winner == humanSeat ? '' : 's'} ${r.points}.',
    HandEnding.knock => '$k knocked and won ${r.points}.',
    HandEnding.undercut =>
      'Undercut! $k knocked, but $w ${r.winner == humanSeat ? 'score' : 'scores'} ${r.points}.',
  };
}
