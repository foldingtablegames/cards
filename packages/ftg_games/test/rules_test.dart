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

    test('runs on TrickGame: the pass and the last trick share a spot', () {
      final g = Hearts(['A', 'B', 'C', 'D'], random: Random(6));
      expect(g, isA<TrickGame>());
      g.play(0, 'pass:${g.hands[0].first.code}');
      final passing = g.view(0);
      expect(passing.pile('passing')!.cards, hasLength(1));
      expect(passing.pile('lastTrick'), isNull);
      expect(passing.hand, hasLength(12));
      for (var s = 0; s < 4; s++) {
        for (final card
            in g.hands[s]
                .where((x) => !g.passing[s].contains(x))
                .take(3 - g.passing[s].length)
                .toList()) {
          g.play(s, 'pass:${card.code}');
        }
        g.play(s, 'confirm');
      }
      final playing = g.view(0);
      expect(playing.pile('passing'), isNull);
      expect(playing.pile('lastTrick'), isNotNull);
      expect(g.awaiting, [g.turn]);
    });

    test('no points on the first trick unless you have nothing else', () {
      final g = Hearts(['A', 'B', 'C', 'D'], random: Random(7));
      g.passingPhase = false;
      g.hands[0]
        ..clear()
        ..addAll(c('2C 3D'));
      g.hands[1]
        ..clear()
        ..addAll(c('QS 5H 9D'));
      g.startPlay(0);
      g.play(0, 'play:2C');
      expect(g.legalCards(1), c('9D'));
      g.hands[1]
        ..clear()
        ..addAll(c('QS 5H'));
      expect(g.legalCards(1), containsAll(c('QS 5H')));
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
      // Between hands the pot has been paid out.
      expect(g.betweenHands, isTrue);
      expect(g.table.seats.fold(0, (n, s) => n + s.chips), 2000);
      expect(g.handsPlayed, 1);
    });

    test('the showdown stays up until everyone presses Next hand', () {
      final g = TexasHoldem(['A', 'B', 'C'], random: Random(4));
      // Everyone calls or checks, so the hand goes to a showdown.
      while (!g.betweenHands) {
        g.play(g.awaiting.single, 'call');
      }
      expect(g.handsPlayed, 1);
      expect(g.awaiting, unorderedEquals([0, 1, 2]));
      final v = g.view(0);
      expect(v.moves.map((m) => m.id), ['next']);
      expect(v.piles.where((p) => p.id.startsWith('shown')), hasLength(3));
      expect(v.piles.first.cards, hasLength(5));
      expect(v.status, contains('wins'));
      expect(v.seatPileCards, 2);

      // Pressing Next hand waits for the others.
      g.play(0, 'next');
      expect(g.betweenHands, isTrue);
      expect(g.awaiting, unorderedEquals([1, 2]));
      expect(g.view(0).moves, isEmpty);
      expect(g.view(0).status, contains('Waiting for'));
      g.play(1, 'next');
      g.play(2, 'next');

      // The next hand starts with no cards left over from the last.
      expect(g.betweenHands, isFalse);
      for (var seat = 0; seat < 3; seat++) {
        final v = g.view(seat);
        expect(v.piles.map((p) => p.id), ['board']);
        expect(v.piles.first.cards, isEmpty);
      }
    });

    test('players out of chips are not waited on, and bots press Next', () {
      final g = TexasHoldem(['A', 'B', 'C'], random: Random(2));
      const bot = TexasHoldemBot();
      final rng = Random(1);
      // Bots play every seat; the game still runs to the end.
      for (var i = 0; i < 20000 && !g.isOver; i++) {
        final s = g.awaiting.first;
        g.play(s, bot.choose(g.view(s), rng));
        if (g.betweenHands) {
          expect(g.awaiting.every((s) => g.table.seats[s].chips > 0), isTrue);
        }
      }
      expect(g.isOver, isTrue);
    });

    test('card conversion round-trips', () {
      for (final card in fullDeck()) {
        expect(TexasHoldem.fromCte(TexasHoldem.toCte(card)), card);
      }
    });
  });
}
