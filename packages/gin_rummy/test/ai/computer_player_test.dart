import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gin_rummy/ai/computer_player.dart';
import 'package:gin_rummy/ai/easy_player.dart';
import 'package:gin_rummy/ai/hard_player.dart';
import 'package:gin_rummy/ai/player_view.dart';
import 'package:gin_rummy/ai/simulation.dart';
import 'package:gin_rummy/engine/engine.dart';

void main() {
  test('player view hides the opponent hand and stock', () {
    final h = GinHand.deal(
      rules: GameRules.standard,
      dealer: 0,
      random: Random(2),
    );
    final v = PlayerView.of(h, 1);
    expect(v.hand, h.hand(1));
    expect(v.opponentKnownCards, isEmpty);
    // Unseen = everything except own hand and the upcard.
    expect(v.unseenCards.length, 52 - 10 - 1);
    expect(v.unseenCards.toSet().intersection(v.hand.toSet()), isEmpty);
  });

  test('picked-up cards become known to the opponent', () {
    final h = GinHand.deal(
      rules: GameRules.standard,
      dealer: 0,
      random: Random(2),
    );
    final up = h.topDiscard!;
    h.takeUpcard(1);
    final v = PlayerView.of(h, 0);
    expect(v.opponentKnownCards, [up]);
    expect(v.unseenCards, isNot(contains(up)));
  });

  final ruleSets = {
    'standard': GameRules.standard,
    'oklahoma': const GameRules(oklahoma: true),
    'straight gin': const GameRules(straightGin: true),
    'ace high, no layoffs': const GameRules(
      aceHighRuns: true,
      layoffsAllowed: false,
    ),
    'round the corner': const GameRules(roundTheCorner: true, targetScore: 50),
  };
  for (final e in ruleSets.entries) {
    test('both opponents finish matches with legal moves: ${e.key}', () {
      for (var seed = 0; seed < 3; seed++) {
        final m = simulateMatch(
          [
            EasyPlayer(random: Random(seed)),
            HardPlayer(random: Random(seed + 99)),
          ],
          rules: e.value,
          random: Random(seed),
        );
        expect(m.isOver, isTrue);
      }
    });
  }

  test('easy player knocks as soon as it can', () {
    // Seat 1 holds a hand that can knock after drawing anything.
    final h = GinHand.deal(
      rules: GameRules.standard,
      dealer: 0,
      deck: _deckWithSeat1(Card.parseList('AS 2S 3S 7H 7D 7C 9H 9D 9C 2D')),
    );
    final p = EasyPlayer(random: Random(1), carelessness: 0);
    h.passUpcard(1);
    h.passUpcard(0);
    p.playTurn(h, 1); // draw
    final move = p.playTurn(h, 1);
    expect(move, isA<Knock>());
  });

  test('hard player goes gin when it can', () {
    final h = GinHand.deal(
      rules: GameRules.standard,
      dealer: 0,
      deck: _deckWithSeat1(
        Card.parseList('AS 2S 3S 7H 7D 7C 9H 9D 9C KD'),
        stockTop: Card.parse('4S'),
      ),
    );
    final p = HardPlayer(random: Random(1));
    h.passUpcard(1);
    h.passUpcard(0);
    p.playTurn(h, 1);
    final move = p.playTurn(h, 1);
    expect(move, isA<Knock>());
    expect(h.result!.ending, HandEnding.gin);
  });

  test('factory returns the right difficulty', () {
    expect(
      ComputerPlayer.forDifficulty(Difficulty.easy).difficulty,
      Difficulty.easy,
    );
    expect(
      ComputerPlayer.forDifficulty(Difficulty.hard).difficulty,
      Difficulty.hard,
    );
  });

  test('hard beats easy more often than not', () {
    var hardWins = 0;
    const n = 40;
    for (var seed = 0; seed < n; seed++) {
      final hardSeat = seed % 2;
      final players = List<ComputerPlayer>.filled(2, EasyPlayer());
      players[hardSeat] = HardPlayer(random: Random(seed));
      players[1 - hardSeat] = EasyPlayer(random: Random(seed + 1000));
      final m = simulateMatch(players, random: Random(seed));
      if (m.winner == hardSeat) hardWins++;
    }
    // ignore: avoid_print
    print('Hard won $hardWins of $n matches');
    expect(hardWins, greaterThan(n * 0.6));
  }, timeout: const Timeout(Duration(minutes: 5)));
}

/// A deck that deals [seat1] to the non-dealer (seat 1, dealer 0).
List<Card> _deckWithSeat1(List<Card> seat1, {Card? stockTop}) {
  final rest = fullDeck()
      .where((c) => !seat1.contains(c) && c != stockTop)
      .toList();
  final top = <Card>[];
  for (var i = 0; i < 10; i++) {
    top.add(seat1[i]);
    top.add(rest.removeLast());
  }
  top.add(rest.removeLast()); // upcard
  if (stockTop != null) top.add(stockTop);
  return [...rest, ...top.reversed];
}
