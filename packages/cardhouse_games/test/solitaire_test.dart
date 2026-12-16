import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:test/test.dart';

List<Card> c(String s) => Card.parseList(s);

void main() {
  group('Klondike', () {
    test('deals 28 cards to seven columns and 24 to the stock', () {
      final g = Klondike(['Me'], random: Random(1));
      for (var i = 0; i < 7; i++) {
        final t = g.pile('t$i');
        expect(t.cards, hasLength(i + 1));
        expect(t.faceDown, i);
      }
      expect(g.pile('stock').cards, hasLength(24));
    });

    test('draw 3 turns three cards; recycling costs 20', () {
      final g = Klondike(['Me'], draw: 3, random: Random(1));
      g.play(0, 'draw');
      expect(g.pile('waste').cards, hasLength(3));
      while (g.pile('stock').cards.isNotEmpty) {
        g.play(0, 'draw');
      }
      g.score = 50;
      g.play(0, 'recycle');
      expect(g.pile('stock').cards, hasLength(24));
      expect(g.score, 30);
    });

    test('only kings go to empty columns; colours alternate', () {
      final g = Klondike(['Me'], random: Random(2));
      final empty = SolitairePile('x', PileKind.tableau);
      expect(g.canDrop(c('KH'), g.pile('waste'), empty), isTrue);
      expect(g.canDrop(c('QH'), g.pile('waste'), empty), isFalse);
      final col = SolitairePile('y', PileKind.tableau)..cards.addAll(c('8S'));
      expect(g.canDrop(c('7H'), g.pile('waste'), col), isTrue);
      expect(g.canDrop(c('7C'), g.pile('waste'), col), isFalse);
    });

    test('moving to a column turns over the card beneath and scores 5', () {
      final g = Klondike(['Me'], random: Random(3));
      final t1 = g.pile('t1'), t2 = g.pile('t2');
      t1.cards
        ..clear()
        ..addAll(c('2C 7H'));
      t1.faceDown = 1;
      t2.cards
        ..clear()
        ..addAll(c('3D 4D 8S'));
      t2.faceDown = 2;
      g.score = 0;
      g.play(0, 'm:t1:1:t2');
      expect(t1.faceDown, 0);
      expect(g.score, 5);
    });

    test('undo puts everything back', () {
      final g = Klondike(['Me'], random: Random(4));
      final before = [
        for (final p in g.piles) p.cards.map((x) => x.code).join(),
      ];
      g.play(0, 'draw');
      g.play(0, 'undo');
      expect([
        for (final p in g.piles) p.cards.map((x) => x.code).join(),
      ], before);
    });

    test('finish plays everything home and scores a win', () {
      var now = DateTime(2026);
      final g = Klondike(['Me'], random: Random(5), clock: () => now);
      for (final p in g.piles) {
        p.cards.clear();
        p.faceDown = 0;
      }
      for (var s = 0; s < 4; s++) {
        g.pile('t$s').cards.addAll([
          for (var r = 13; r >= 1; r--) Card(r, Suit.values[s]),
        ]);
      }
      expect(g.canFinish, isTrue);
      now = now.add(const Duration(seconds: 100));
      g.play(0, 'finish');
      expect(g.won, isTrue);
      expect(g.finalScore, g.score + 7000);
    });
  });

  group('FreeCell', () {
    test('deals all 52 face up', () {
      final g = FreeCell(['Me'], random: Random(1));
      final cols = g.ofKind(PileKind.tableau).toList();
      expect(cols.map((t) => t.cards.length), [7, 7, 7, 7, 6, 6, 6, 6]);
      expect(cols.every((t) => t.faceDown == 0), isTrue);
    });

    test('run length is limited by free cells and empty columns', () {
      final g = FreeCell(['Me'], random: Random(1));
      expect(g.maxRun(toEmptyColumn: false), 5);
      g.pile('c0').cards.add(const Card(1, Suit.spades));
      expect(g.maxRun(toEmptyColumn: false), 4);
      g.pile('t7').cards.clear();
      expect(g.maxRun(toEmptyColumn: false), 8);
      expect(g.maxRun(toEmptyColumn: true), 4);
    });
  });

  group('Spider', () {
    test('deals 54 cards, 50 in the stock', () {
      for (final suits in [1, 2, 4]) {
        final g = Spider(['Me'], suits: suits, random: Random(1));
        final dealt = g
            .ofKind(PileKind.tableau)
            .fold(0, (n, t) => n + t.cards.length);
        expect(dealt, 54);
        expect(g.pile('stock').cards, hasLength(50));
      }
    });

    test('a full suit run is cleared and scores 100', () {
      final g = Spider(['Me'], random: Random(2));
      final t = g.pile('t0');
      t.cards
        ..clear()
        ..addAll([for (var r = 13; r >= 2; r--) Card(r, Suit.spades)]);
      t.faceDown = 0;
      final t1 = g.pile('t1');
      t1.cards
        ..clear()
        ..addAll(c('9H AS'));
      t1.faceDown = 0;
      final before = g.score;
      g.play(0, 'm:t1:1:t0');
      expect(g.completed, 1);
      expect(t.cards, isEmpty);
      expect(g.score, before - 1 + 100);
    });

    test("can't deal with an empty column", () {
      final g = Spider(['Me'], random: Random(3));
      expect(g.moves(0).any((m) => m.id == 'deal'), isTrue);
      g.pile('t3').cards.clear();
      expect(g.moves(0).any((m) => m.id == 'deal'), isFalse);
    });
  });

  test('the greedy bot wins some Klondike and FreeCell deals', () {
    var wins = 0;
    for (var seed = 0; seed < 30; seed++) {
      for (final g in <SolitaireGame>[
        Klondike(['Me'], random: Random(seed)),
        FreeCell(['Me'], random: Random(seed)),
      ]) {
        playOut(g, (_) => const SolitaireBot(), Random(seed));
        if (g.won) wins++;
      }
    }
    expect(wins, greaterThan(0));
  });
}
