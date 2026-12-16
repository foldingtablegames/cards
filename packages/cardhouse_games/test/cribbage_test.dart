import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:test/test.dart';

List<Card> cards(String s) => Card.parseList(s);
int hand(String h, String starter, {bool crib = false}) =>
    Cribbage.scoreHand(cards(h), Card.parse(starter), isCrib: crib).$1;
int peg(String seq) {
  final c = cards(seq);
  return Cribbage.pegPoints(c, c.fold(0, (n, x) => n + Cribbage.value(x)));
}

void main() {
  test('hand counts', () {
    expect(hand('5C 5D 5H JS', '5S'), 29);
    expect(hand('5C 5D 5H 5S', 'JD'), 28);
    expect(hand('2C 3D 4H 9S', 'KD'), 3 + 4); // run of 3, 2+3+K, 2+4+9
    expect(hand('7C 8C 8D 9H', 'AS'), 2 * 2 + 2 + 3 * 2 - 2 + 2);
    expect(hand('2H 4H 6H 8H', 'KS'), 4);
    expect(hand('2H 4H 6H 8H', 'KS', crib: true), 0);
    expect(hand('2H 4H 6H 8H', 'QH', crib: true), 5);
    expect(hand('JC 2D 4H 8S', 'AC'), 1 + 4); // nobs, J+4+A, 2+4+8+A
    expect(hand('2C 4D 6H QS', '8H'), 0);
  });

  test('pegging counts', () {
    expect(peg('7C 8D'), 2);
    expect(peg('5C 5D'), 2);
    expect(peg('5C 5D 5H'), 6 + 2); // and fifteen
    expect(peg('4C 4D 4H 4S'), 12);
    expect(peg('3C 5D 4H'), 3);
    expect(peg('3C 5D 4H 6S'), 4);
    expect(peg('KC QD JH AS'), 2 * 0 + 2); // 31
    expect(peg('KC 5D 6H'), 0);
  });

  test('two players throw two each; the starter is cut after throwing', () {
    final g = Cribbage(['a', 'b'], random: Random(1));
    expect(g.hands[0], hasLength(6));
    for (final s in [0, 1]) {
      for (final c in g.hands[s].take(2).toList()) {
        g.play(s, 'throw:${c.code}');
      }
      expect(
        g.view(s).piles.firstWhere((p) => p.id == 'starter').cards.single.card,
        isNull,
      );
      g.play(s, 'confirm');
    }
    expect(g.crib, hasLength(4));
    expect(g.phase, 'play');
    expect(g.turn, isNot(g.dealer));
  });

  test('three players: one card from the deck goes in the crib', () {
    final g = Cribbage(['a', 'b', 'c'], random: Random(2));
    expect(g.crib, hasLength(1));
    expect(g.hands[0], hasLength(5));
  });

  test('count never passes 31 and the game reaches 121', () {
    for (var seed = 0; seed < 10; seed++) {
      final rng = Random(seed);
      final g = Cribbage(['a', 'b'], random: rng);
      while (!g.isOver) {
        final s = g.awaiting.first;
        g.play(s, const CribbageBot().choose(g.view(s), rng));
        expect(g.count, lessThanOrEqualTo(31));
      }
      expect(g.score.reduce(max), 121);
    }
  });

  test('smart bots beat random ones', () {
    var wins = 0;
    for (var seed = 0; seed < 20; seed++) {
      final rng = Random(seed);
      final g = Cribbage(['a', 'b'], random: rng);
      playOut(g, (s) => s == 0 ? const CribbageBot() : const RandomBot(), rng);
      if (g.placements[0] == 0) wins++;
    }
    expect(wins, greaterThan(13));
  });
}
