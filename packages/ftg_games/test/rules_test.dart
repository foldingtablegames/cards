import 'dart:math';

import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:test/test.dart';

List<Card> c(String s) => Card.parseList(s);

void main() {
  group('Crazy Eights', () {
    test('only matching cards and eights are playable', () {
      final g = CrazyEights(['A', 'B'], random: Random(1));
      g.discard.add(Card.parse('5H'));
      g.activeSuit = Suit.hearts;
      g.hands[g.turn]
        ..clear()
        ..addAll(c('2H 5C 8S KD'));
      final ids = g.moves(g.turn).map((m) => m.id).toSet();
      expect(ids, containsAll(['play:2H', 'play:5C', 'play:8S:C', 'draw']));
      expect(ids, isNot(contains('play:KD')));
    });

    test('an eight changes the suit', () {
      final g = CrazyEights(['A', 'B'], random: Random(1));
      final t = g.turn;
      g.hands[t]
        ..clear()
        ..addAll(c('8S 3C'));
      g.play(t, 'play:8S:D');
      expect(g.activeSuit, Suit.diamonds);
      expect(g.turn, isNot(t));
    });

    test('emptying your hand wins', () {
      final g = CrazyEights(['A', 'B', 'C'], random: Random(2));
      final t = g.turn;
      g.hands[t]
        ..clear()
        ..add(const Card(8, Suit.clubs));
      g.play(t, 'play:8C:H');
      expect(g.isOver, isTrue);
      expect(g.placements[t], 0);
    });
  });

  group('Go Fish', () {
    test(
      'a successful ask takes every card of that rank and keeps the turn',
      () {
        final g = GoFish(['A', 'B'], random: Random(3));
        g.turn = 0;
        g.hands[0]
          ..clear()
          ..addAll(c('7H 2C'));
        g.hands[1]
          ..clear()
          ..addAll(c('7S 7D 9C'));
        g.play(0, 'ask:1:7');
        expect(g.hands[0].where((x) => x.rank == 7), hasLength(3));
        expect(g.hands[1], c('9C'));
        expect(g.turn, 0);
      },
    );

    test('four of a kind becomes a book', () {
      final g = GoFish(['A', 'B'], random: Random(3));
      g.turn = 0;
      g.hands[0]
        ..clear()
        ..addAll(c('7H 7C 7D 2C'));
      g.hands[1]
        ..clear()
        ..addAll(c('7S 9C'));
      final before = g.books[0].length;
      g.play(0, 'ask:1:7');
      expect(g.books[0].length, before + 1);
      expect(g.books[0].last, 7);
    });
  });

  group('Old Maid', () {
    test('deals 51 cards with no pairs left in any hand', () {
      final g = OldMaid(['A', 'B', 'C'], random: Random(4));
      for (final h in g.hands) {
        final ranks = h.map((x) => x.rank).toList();
        expect(ranks.toSet().length, ranks.length);
      }
      final total =
          g.hands.fold(0, (n, h) => n + h.length) +
          g.pairs.fold(0, (n, p) => n + p * 2);
      expect(total, 51);
    });

    test('the Old Maid holder loses', () {
      final g = OldMaid(['A', 'B'], random: Random(5));
      playOut(g, (_) => const OldMaidBot(), Random(5));
      final loser = g.loser!;
      expect(g.hands[loser], [OldMaid.oldMaid]);
      expect(g.placements[loser], 1);
    });
  });

  group('Hearts', () {
    test('first hand passes left and the 2 of clubs leads', () {
      final g = Hearts(['A', 'B', 'C', 'D'], random: Random(6));
      expect(g.passDirection, PassDirection.left);
      expect(g.awaiting, [0, 1, 2, 3]);
      for (var s = 0; s < 4; s++) {
        for (final card in g.hands[s].take(3).toList()) {
          g.play(s, 'pass:${card.code}');
        }
        g.play(s, 'confirm');
      }
      expect(g.passingPhase, isFalse);
      expect(g.hands.every((h) => h.length == 13), isTrue);
      expect(g.moves(g.turn).map((m) => m.id), ['play:2C']);
    });

    test('shooting the moon gives everyone else 26', () {
      final g = Hearts(['A', 'B', 'C', 'D'], random: Random(6));
      g.taken[2].addAll(fullDeck().where((x) => Hearts.points(x) > 0));
      g.history.clear();
      g.handNumber = 0;
      // Score directly.
      g.tricksPlayed = 13;
      final before = List.of(g.scores);
      // ignore: invalid_use_of_protected_member
      g.debugScoreHand();
      expect(g.scores[2] - before[2], 0);
      expect(g.scores[0] - before[0], 26);
    });

    test("can't lead hearts before they're broken", () {
      final g = Hearts(['A', 'B', 'C', 'D'], random: Random(8));
      g.passingPhase = false;
      g.tricksPlayed = 1;
      g.leader = g.turn = 0;
      g.hands[0]
        ..clear()
        ..addAll(c('2H 3C'));
      expect(g.legalCards(0), c('3C'));
      g.heartsBroken = true;
      expect(g.legalCards(0), containsAll(c('2H 3C')));
    });
  });

  group("Texas Hold'em", () {
    test('heads-up hand pays the pot to someone', () {
      final g = TexasHoldem(['A', 'B'], random: Random(9));
      final total = g.table.seats.fold(0, (n, s) => n + s.chips) + g.table.pot;
      expect(total, 2000);
      final s = g.awaiting.single;
      g.play(s, 'fold');
      expect(g.table.seats.fold(0, (n, s) => n + s.chips) + g.table.pot, 2000);
      expect(g.handsPlayed, 1);
    });

    test('a new hand starts with no cards left over from the last', () {
      final g = TexasHoldem(['A', 'B', 'C'], random: Random(4));
      // Everyone calls or checks, so hands go to a showdown.
      for (var i = 0; i < 400 && g.handsPlayed < 3 && !g.isOver; i++) {
        final s = g.awaiting.single;
        g.play(s, 'call');
      }
      expect(g.handsPlayed, greaterThanOrEqualTo(3));
      for (var seat = 0; seat < 3; seat++) {
        final v = g.view(seat);
        expect(v.piles.map((p) => p.id), ['board']);
        expect(v.seatPileCards, 0);
      }
    });

    test('card conversion round-trips', () {
      for (final card in fullDeck()) {
        expect(TexasHoldem.fromCte(TexasHoldem.toCte(card)), card);
      }
    });
  });
}
