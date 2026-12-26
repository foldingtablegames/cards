import 'dart:math';

import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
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

  group('Yukon', () {
    test('deals all 52 cards: one, then i face down and five face up', () {
      final g = Yukon(['Me'], random: Random(1));
      var total = 0;
      for (var i = 0; i < 7; i++) {
        final t = g.pile('t$i');
        expect(t.cards, hasLength(i == 0 ? 1 : i + 5));
        expect(t.faceDown, i);
        total += t.cards.length;
      }
      expect(total, 52);
      expect(g.piles.where((p) => p.kind == PileKind.stock), isEmpty);
    });

    test('any face-up card moves with whatever is on top of it', () {
      final g = Yukon(['Me'], random: Random(2));
      final t1 = g.pile('t1'), t2 = g.pile('t2');
      t1.cards
        ..clear()
        ..addAll(c('2C 7H 3S KD'));
      t1.faceDown = 1;
      t2.cards
        ..clear()
        ..addAll(c('4D 8S'));
      t2.faceDown = 1;
      // 7H with 3S and KD on top: not in order, but it may still move.
      expect(g.canPick(t1, 1), isTrue);
      expect(g.canPick(t1, 0), isFalse);
      g.play(0, 'm:t1:1:t2');
      expect(t2.cards, c('4D 8S 7H 3S KD'));
      expect(t1.faceDown, 0);
      expect(g.score, 5);
    });

    test('only Kings go to empty columns', () {
      final g = Yukon(['Me'], random: Random(3));
      final empty = SolitairePile('x', PileKind.tableau);
      expect(g.canDrop(c('KH 4C'), g.pile('t1'), empty), isTrue);
      expect(g.canDrop(c('QH'), g.pile('t1'), empty), isFalse);
    });
  });

  group('Golf', () {
    test('deals seven columns of five, one card to the waste, 16 in stock', () {
      final g = Golf(['Me'], random: Random(1));
      for (var i = 0; i < 7; i++) {
        expect(g.pile('t$i').cards, hasLength(5));
        expect(g.pile('t$i').faceDown, 0);
      }
      expect(g.pile('waste').cards, hasLength(1));
      expect(g.pile('stock').cards, hasLength(16));
      expect(g.gameId, 'golf-solitaire');
    });

    test('plays one higher or lower onto the waste; no wrapping', () {
      final g = Golf(['Me'], random: Random(2));
      final waste = g.pile('waste');
      final t0 = g.pile('t0');
      waste.cards
        ..clear()
        ..addAll(c('7S'));
      expect(g.canDrop(c('8H'), t0, waste), isTrue);
      expect(g.canDrop(c('6D'), t0, waste), isTrue);
      expect(g.canDrop(c('9D'), t0, waste), isFalse);
      waste.cards
        ..clear()
        ..addAll(c('KS'));
      expect(g.canDrop(c('AH'), t0, waste), isFalse);
      expect(g.canDrop(c('QH'), t0, waste), isTrue);
    });

    test('only the top card of a column can be played', () {
      final g = Golf(['Me'], random: Random(3));
      final t0 = g.pile('t0');
      expect(g.canPick(t0, 4), isTrue);
      expect(g.canPick(t0, 3), isFalse);
    });

    test('clearing the columns scores a point a card and 5 per stock card', () {
      final g = Golf(['Me'], random: Random(4));
      for (var i = 1; i < 7; i++) {
        g.pile('t$i').cards.clear();
      }
      g.pile('t0').cards
        ..clear()
        ..addAll(c('8H'));
      g.pile('waste').cards
        ..clear()
        ..addAll(c('7S'));
      g.score = 34;
      final stock = g.pile('stock').cards.length;
      g.play(0, 'm:t0:0:waste');
      expect(g.won, isTrue);
      expect(g.score, 35 + 5 * stock);
      expect(g.finalScore, g.score);
    });

    test('the deal ends with no play and no stock, and still scores', () {
      final g = Golf(['Me'], random: Random(5));
      g.pile('stock').cards.clear();
      for (var i = 0; i < 7; i++) {
        g.pile('t$i').cards
          ..clear()
          ..addAll(c('2C'));
      }
      g.pile('t0').cards
        ..clear()
        ..addAll(c('JH 8H'));
      g.pile('waste').cards
        ..clear()
        ..addAll(c('7S'));
      g.score = 20;
      g.play(0, 'm:t0:1:waste');
      expect(g.isOver, isTrue);
      expect(g.won, isFalse);
      expect(g.finalScore, 21);
      expect(g.moves(0), isEmpty);
    });
  });

  group('Pyramid', () {
    test('deals 28 cards in seven rows and 24 to the stock', () {
      final g = Pyramid(['Me'], random: Random(1));
      expect(g.piles.where((p) => p.kind == PileKind.pyramid), hasLength(28));
      expect(g.pile('stock').cards, hasLength(24));
      expect(Pyramid.place(0), (0, 0));
      expect(Pyramid.place(27), (6, 6));
      expect(Pyramid.coveredBy(0), [1, 2]);
      expect(Pyramid.coveredBy(4), [7, 8]);
      expect(Pyramid.coveredBy(21), isEmpty);
    });

    test('only uncovered cards can be played', () {
      final g = Pyramid(['Me'], random: Random(2));
      expect(g.canPick(g.pile('p21'), 0), isTrue);
      expect(g.canPick(g.pile('p15'), 0), isFalse);
      g.pile('p21').cards.clear();
      g.pile('p22').cards.clear();
      expect(g.canPick(g.pile('p15'), 0), isTrue);
    });

    test('pairs adding up to 13 go out together; Kings alone', () {
      final g = Pyramid(['Me'], random: Random(3));
      g.pile('p21').cards
        ..clear()
        ..addAll(c('5H'));
      g.pile('p22').cards
        ..clear()
        ..addAll(c('8C'));
      g.pile('p23').cards
        ..clear()
        ..addAll(c('KD'));
      expect(g.canDrop(c('5H'), g.pile('p21'), g.pile('p22')), isTrue);
      expect(g.canDrop(c('5H'), g.pile('p21'), g.pile('p23')), isFalse);
      g.score = 0;
      g.play(0, 'm:p21:0:p22');
      expect(g.pile('p21').cards, isEmpty);
      expect(g.pile('p22').cards, isEmpty);
      expect(g.pile('done').cards, hasLength(2));
      expect(g.score, 10);
      g.play(0, 'm:p23:0:done');
      expect(g.pile('done').cards, hasLength(3));
      expect(g.score, 15);
    });

    test('the waste turns over twice: three times through the stock', () {
      final g = Pyramid(['Me'], random: Random(4));
      for (var pass = 1; pass <= 3; pass++) {
        while (g.pile('stock').cards.isNotEmpty) {
          g.play(0, 'draw');
        }
        final again = g.moves(0).any((m) => m.id == 'recycle');
        expect(again, pass < 3);
        if (again) g.play(0, 'recycle');
      }
    });

    test('ends when nothing can be played and the stock is spent', () {
      final g = Pyramid(['Me'], random: Random(5));
      g.pile('stock').cards.clear();
      g.pile('waste').cards.clear();
      for (final p in g.piles.where((p) => p.kind == PileKind.pyramid)) {
        p.cards
          ..clear()
          ..addAll(c('2C'));
      }
      expect(g.stuck, isTrue);
      expect(g.isOver, isTrue);
      expect(g.finalScore, isNull);
    });
  });

  test('the greedy bot finishes Yukon, Pyramid and Golf deals', () {
    var golfScores = 0;
    for (var seed = 0; seed < 20; seed++) {
      for (final g in <SolitaireGame>[
        Yukon(['Me'], random: Random(seed)),
        Pyramid(['Me'], random: Random(seed)),
        Golf(['Me'], random: Random(seed)),
      ]) {
        playOut(g, (_) => const SolitaireBot(), Random(seed));
        expect(g.isOver, isTrue);
        if (g is Golf && g.finalScore != null) golfScores++;
      }
    }
    expect(golfScores, greaterThan(0));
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
