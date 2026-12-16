import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:test/test.dart';

List<Card> cards(String s) => Card.parseList(s);

double winRate(String id, int players, {int games = 20}) {
  final def = gameRegistry[id]!;
  var wins = 0;
  for (var seed = 0; seed < games; seed++) {
    final rng = Random(seed);
    final g = def.create([for (var i = 0; i < players; i++) 'P$i'], rng);
    playOut(
      g,
      (s) => s.isEven ? def.bot(BotLevel.normal, s) : const RandomBot(),
      rng,
    );
    if (g.placements[0] == 0) wins++;
  }
  return wins / games;
}

void main() {
  group('Sets and runs', () {
    test('sets need distinct suits, runs one suit in a row', () {
      expect(StandardMelds.isSet(cards('7H 7S 7D')), isTrue);
      expect(StandardMelds.isSet(cards('7H 7S')), isFalse);
      expect(StandardMelds.isRun(cards('3H 4H 5H')), isTrue);
      expect(StandardMelds.isRun(cards('AH 2H 3H')), isTrue);
      expect(StandardMelds.isRun(cards('QH KH AH')), isTrue);
      expect(StandardMelds.isRun(cards('KH AH 2H')), isFalse);
      expect(StandardMelds.isRun(cards('3H 4S 5H')), isFalse);
    });

    test('findMelds finds sets and the longest runs', () {
      final found = StandardMelds.findMelds(cards('5S 6S 7S 8S 9D 9H 9C 2C'));
      expect(found.first, hasLength(4));
      expect(found.any(StandardMelds.isSet), isTrue);
    });
  });

  group('Rummy', () {
    test('deal sizes', () {
      expect(Rummy(['a', 'b']).hands.first, hasLength(10));
      expect(Rummy(['a', 'b', 'c', 'd']).hands.first, hasLength(7));
      expect(Rummy(['a', 'b', 'c', 'd', 'e']).hands.first, hasLength(6));
    });

    test('select, meld and go out; the winner scores the others\' cards', () {
      final g = Rummy(['a', 'b'], random: Random(1));
      final s = g.turn;
      g.play(s, 'draw');
      g.hands[s]
        ..clear()
        ..addAll(cards('5S 6S 7S KD'));
      g.hands[1 - s]
        ..clear()
        ..addAll(cards('KH QH 3C'));
      for (final c in ['5S', '6S', '7S']) {
        g.play(s, 'sel:$c');
      }
      expect(g.moves(s).map((m) => m.id), contains('meld'));
      g.play(s, 'meld');
      expect(g.melds.single.cards, cards('5S 6S 7S'));
      g.play(s, 'sel:KD');
      g.play(s, 'discard');
      expect(g.score[s], 23);
    });

    test('a card taken from the discards cannot be thrown straight back', () {
      final g = Rummy(['a', 'b'], random: Random(2));
      final s = g.turn;
      final top = g.discard.last;
      g.play(s, 'take:${g.discard.length - 1}');
      g.play(s, 'sel:${top.code}');
      expect(g.moves(s).map((m) => m.id), isNot(contains('discard')));
    });

    test('smart bots beat random ones', () {
      expect(winRate('rummy', 2), greaterThan(0.8));
    });
  });

  group('Rummy 500', () {
    test('digging into the pile means using that card first', () {
      final g = Rummy500(['a', 'b'], random: Random(3));
      final s = g.turn;
      g.discard
        ..clear()
        ..addAll(cards('9C 2D 4H'));
      g.hands[s]
        ..clear()
        ..addAll(cards('9S 9H KD QS'));
      final takes = g.moves(s).where((m) => m.id.startsWith('take:'));
      expect(takes.map((m) => m.id), containsAll(['take:2', 'take:0']));
      expect(takes.map((m) => m.id), isNot(contains('take:1')));
      g.play(s, 'take:0');
      expect(g.mustUse, Card.parse('9C'));
      // Can't discard yet, and other melds must include the 9♣.
      g.play(s, 'sel:KD');
      expect(g.moves(s).map((m) => m.id), isNot(contains('discard')));
      g.play(s, 'clear');
      expect(g.moves(s).map((m) => m.id), contains('giveback'));
      for (final c in ['9C', '9S', '9H']) {
        g.play(s, 'sel:$c');
      }
      g.play(s, 'meld');
      expect(g.mustUse, isNull);
    });

    test('putting cards back restores the pile', () {
      final g = Rummy500(['a', 'b'], random: Random(4));
      final s = g.turn;
      g.discard
        ..clear()
        ..addAll(cards('9C 2D 4H'));
      g.hands[s]
        ..clear()
        ..addAll(cards('9S 9H KD'));
      g.play(s, 'take:0');
      g.play(s, 'giveback');
      expect(g.discard, cards('9C 2D 4H'));
      expect(g.hands[s], hasLength(3));
      expect(g.drawing, isTrue);
    });

    test('card values', () {
      expect(Rummy500.value(Card.parse('AS')), 15);
      expect(Rummy500.value(Card.parse('10S')), 10);
      expect(Rummy500.value(Card.parse('9S')), 5);
    });
  });

  group('Kings Corner', () {
    test(
      'kings start in the corners and cards build down in alternating colours',
      () {
        for (var seed = 0; seed < 20; seed++) {
          final g = KingsCorner(['a', 'b'], random: Random(seed));
          for (final s in KingsCorner.sides) {
            expect(g.piles[s]!.single.rank, isNot(13));
          }
          for (final k in KingsCorner.corners) {
            expect(g.piles[k]!.every((c) => c.rank == 13), isTrue);
          }
        }
        expect(KingsCorner.fits(Card.parse('6H'), Card.parse('7S')), isTrue);
        expect(KingsCorner.fits(Card.parse('6H'), Card.parse('7D')), isFalse);
      },
    );

    test(
      'a side pile moves onto another it fits, and kings only fill corners',
      () {
        final g = KingsCorner(['a', 'b'], random: Random(5));
        g.piles['n']!
          ..clear()
          ..add(Card.parse('8H'));
        g.piles['e']!
          ..clear()
          ..add(Card.parse('9S'));
        for (final k in KingsCorner.corners) {
          g.piles[k]!.clear();
        }
        expect(g.canMove('n', 'e'), isTrue);
        g.play(g.turn, 'move:n:e');
        expect(g.piles['n'], isEmpty);
        expect(g.canPlace(Card.parse('KS'), 'n'), isFalse);
        expect(g.canPlace(Card.parse('KS'), 'nw'), isTrue);
        expect(g.canPlace(Card.parse('5D'), 'n'), isTrue);
      },
    );

    test('going out charges everyone else', () {
      final g = KingsCorner(['a', 'b'], random: Random(6));
      final s = g.turn, o = 1 - s;
      g.piles['n']!
        ..clear()
        ..add(Card.parse('8H'));
      g.hands[s]
        ..clear()
        ..add(Card.parse('7S'));
      g.hands[o]
        ..clear()
        ..addAll(cards('KD 4C 5C'));
      g.play(s, 'play:7S:n');
      expect(g.score[o], 12);
      expect(g.score[s], 0);
    });
  });

  group('Canasta', () {
    test('melds need two naturals and at most three 2s', () {
      List<List<Card>>? p(String s, {Set<int> taken = const {}}) =>
          Canasta.partition(cards(s), taken: taken);
      expect(p('KH KS KD'), hasLength(1));
      expect(p('KH KS 2D'), hasLength(1));
      expect(p('KH 2S 2D'), isNull);
      expect(p('KH KS 2D 2C 2H 2S'), isNull);
      expect(p('KH KS 2D 2C 2H'), hasLength(1));
      expect(p('KH KS 7D 7C 2H 2S'), hasLength(2));
      expect(p('KH KS KD', taken: {13}), isNull);
      expect(p('3S 3C 3S'), isNull);
    });

    test('the first meld must reach the minimum', () {
      final g = Canasta(['a', 'b'], random: Random(7));
      final s = g.turn;
      g.play(s, 'draw');
      g.hands[s]
        ..clear()
        ..addAll(cards('5H 5S 5D 9C 9D'));
      for (final c in ['5H', '5S', '5D']) {
        g.play(s, 'sel:$c');
      }
      expect(g.moves(s).map((m) => m.id), isNot(contains('meld')));
      g.hands[s]
        ..clear()
        ..addAll(cards('9C 9D 5C'));
      g.selected
        ..clear()
        ..addAll(cards('AS AC AH'));
      // Three Aces are worth 60.
      expect(g.moves(s).map((m) => m.id), contains('meld'));
    });

    test('a frozen pile needs two naturals; black 3s block it', () {
      final g = Canasta(['a', 'b'], random: Random(8));
      final s = g.turn;
      g.discard
        ..clear()
        ..addAll(cards('4C 9H AH'));
      g.hands[s]
        ..clear()
        ..addAll(cards('AS AD KS 5C 6C'));
      expect(g.pickupPlan(s), isNotNull);
      g.discard.add(Card.parse('3S'));
      expect(g.pickupPlan(s), isNull);
      g.discard
        ..removeLast()
        ..removeLast()
        ..add(Card.parse('QH'));
      g.hands[s]
        ..clear()
        ..addAll(cards('QS 2D 5C 6C'));
      // Frozen (no melds yet): one natural and a 2 isn't enough.
      expect(g.pickupPlan(s), isNull);
    });

    test('going out needs a canasta', () {
      final g = Canasta(['a', 'b', 'c', 'd'], random: Random(9));
      final s = g.turn;
      g.play(s, 'draw');
      final side = g.sideOf(s);
      g.melds[side].add(CanastaMeld(13)..cards.addAll(cards('KH KS KD')));
      g.hands[s]
        ..clear()
        ..addAll(cards('KC 7D'));
      g.play(s, 'sel:KC');
      // Adding the K would leave one card you could never get rid of.
      expect(g.moves(s).map((m) => m.id), isNot(contains('add:0')));
      g.melds[side].first.cards.addAll(cards('KC KH KS 2C'));
      expect(g.hasCanasta(side), isTrue);
      expect(g.moves(s).map((m) => m.id), contains('add:0'));
    });

    test('canastas and red 3s score', () {
      final g = Canasta(['a', 'b'], random: Random(10));
      for (final h in g.hands) {
        h.clear();
      }
      g.redThrees[0]
        ..clear()
        ..addAll(cards('3H 3D'));
      g.redThrees[1]
        ..clear()
        ..add(Card.parse('3H'));
      g.melds[0]
        ..clear()
        ..add(CanastaMeld(13)..cards.addAll(cards('KH KS KD KC KH KS KD')));
      g.melds[1].clear();
      g.hands[1].add(Card.parse('5C'));
      g.debugEndHand(0);
      // 70 in kings + 500 natural canasta + 200 red 3s + 100 for going out.
      expect(g.score[0], 870);
      // Red 3 counts against a side that never melded, and the 5 in hand.
      expect(g.score[1], -105);
    });

    test('smart bots beat random ones', () {
      expect(winRate('canasta', 4, games: 10), greaterThan(0.7));
    });
  });
}
