import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:test/test.dart';

const four = ['N', 'E', 'S', 'W'];
List<Card> cards(String s) => Card.parseList(s);

/// Plays bids for everyone until cards are being played.
void bidAll(TrickGame g, String Function(int seat) move) {
  while (!g.playing && !g.isOver) {
    final s = g.awaiting.single;
    g.play(s, move(s));
  }
}

/// Plays smart bots for [smartTeam] against random bots and returns how
/// often that side won.
double winRate(String id, {int games = 30}) {
  final def = gameRegistry[id]!;
  var wins = 0;
  for (var seed = 0; seed < games; seed++) {
    final rng = Random(seed);
    final g = def.create(four, rng);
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
  group('Spades', () {
    test('spades cannot be led until broken', () {
      final g = Spades(four, random: Random(1));
      bidAll(g, (_) => 'bid:3');
      final lead = g.turn;
      g.hands[lead]
        ..clear()
        ..addAll(cards('AS 2H 3D'));
      final legal = g.legalCards(lead);
      expect(legal, isNot(contains(Card.parse('AS'))));
      g.hands[lead]
        ..clear()
        ..addAll(cards('AS KS'));
      expect(g.legalCards(lead), hasLength(2));
    });

    test('nil, contracts and bags score', () {
      final g = Spades(four, random: Random(2));
      bidAll(g, (s) => ['bid:0', 'bid:4', 'bid:5', 'bid:3'][s]);
      // Fake the tricks: N took none (nil made), S took 6 (1 bag),
      // E/W bid 7 and took 7.
      g.tricksWon.setAll(0, [0, 4, 6, 3]);
      g.bags[0] = 9;
      g.handFinished();
      // N/S: nil +100, contract 5 made with 6 -> 51, bags 10 -> -100.
      expect(g.score[0], 100 + 51 - 100);
      expect(g.bags[0], 0);
      expect(g.score[1], 70);
    });

    test('smart bots beat random ones', () {
      expect(winRate('spades'), greaterThan(0.8));
    });
  });

  group('Oh Hell', () {
    test('hands shrink to one card and the dealer is hooked', () {
      final g = OhHell(['A', 'B', 'C', 'D'], random: Random(3));
      expect(g.roundSizes.first, 10);
      expect(g.roundSizes.last, 1);
      expect(g.trump, g.turnUp!.suit);
      // Everyone but the dealer bids 3: total 9 of 10, so dealer can't bid 1.
      while (g.bidder != g.dealer) {
        g.play(g.bidder!, 'bid:3');
      }
      final ids = g.moves(g.dealer).map((m) => m.id);
      expect(ids, isNot(contains('bid:1')));
      expect(ids, contains('bid:0'));
    });

    test('exact bids score 10 plus the bid', () {
      final g = OhHell(['A', 'B', 'C'], random: Random(4));
      bidAll(g, (_) => 'bid:2');
      g.tricksWon.setAll(0, [2, 3, 0]);
      g.handFinished();
      expect(g.score, [12, 0, 0]);
    });
  });

  group('Whist', () {
    test("the dealer's last card is trump; tricks over six score", () {
      final g = Whist(four, random: Random(5));
      expect(g.trump, g.hands[g.dealer].last.suit);
      g.tricksWon.setAll(0, [5, 2, 4, 2]);
      final before = g.score[0];
      g.handFinished();
      expect(g.score[0], before + 3);
    });

    test('smart bots beat random ones', () {
      expect(winRate('whist'), greaterThan(0.8));
    });
  });

  group('Euchre', () {
    test('24 cards, bowers rank highest and the left bower is a trump', () {
      final g = Euchre(four, random: Random(6));
      expect(g.newDeck(), hasLength(24));
      g.trump = Suit.hearts;
      final right = Card.parse('JH'), left = Card.parse('JD');
      expect(g.suitOf(left), Suit.hearts);
      expect(g.beats(right, left), isTrue);
      expect(g.beats(left, Card.parse('AH')), isTrue);
      expect(g.beats(Card.parse('9H'), Card.parse('AS')), isTrue);
    });

    test('the dealer is stuck in the second round', () {
      final g = Euchre(four, random: Random(7));
      for (var i = 0; i < 4; i++) {
        g.play(g.bidder!, 'pass');
      }
      expect(g.callRound, 2);
      for (var i = 0; i < 3; i++) {
        g.play(g.bidder!, 'pass');
      }
      expect(g.bidder, g.dealer);
      expect(g.moves(g.dealer).map((m) => m.id), isNot(contains('pass')));
    });

    test('ordering up gives the dealer the card to discard', () {
      final g = Euchre(four, random: Random(8));
      final up = g.turnUp!;
      g.play(g.bidder!, 'order');
      expect(g.hands[g.dealer], contains(up));
      expect(g.hands[g.dealer], hasLength(6));
      final c = g.hands[g.dealer].first;
      g.play(g.dealer, 'discard:${c.code}');
      expect(g.playing, isTrue);
      expect(g.hands[g.dealer], hasLength(5));
      expect(g.trump, up.suit);
    });

    test('going alone sits partner out and a march scores 4', () {
      final g = Euchre(four, random: Random(9));
      final maker = g.bidder!;
      g.play(maker, 'order-alone');
      if (!g.playing) g.play(g.dealer, g.moves(g.dealer).first.id);
      expect(g.sittingOut[(maker + 2) % 4], isTrue);
      expect(g.awaiting, isNot(contains((maker + 2) % 4)));
      g.tricksWon[maker] = 5;
      g.handFinished();
      expect(g.score[maker % 2], 4);
    });

    test('smart bots beat random ones', () {
      expect(winRate('euchre'), greaterThan(0.75));
    });
  });

  group('Bridge', () {
    test('duplicate scores', () {
      int sc(int l, int s, int x, bool v, int t) => Bridge.contractScore(
        level: l,
        strain: s,
        doubled: x,
        vulnerable: v,
        tricks: t,
      );
      expect(sc(4, 3, 0, false, 10), 420);
      expect(sc(3, 4, 0, true, 9), 600);
      expect(sc(1, 4, 0, false, 8), 120);
      expect(sc(2, 0, 0, false, 8), 90);
      expect(sc(4, 2, 1, false, 7), -500);
      expect(sc(4, 2, 1, true, 7), -800);
      expect(sc(3, 4, 0, false, 7), -100);
      expect(sc(7, 4, 2, true, 13), 2980);
      expect(sc(6, 3, 0, false, 12), 980);
      expect(sc(2, 2, 1, false, 9), 570);
    });

    test('bids take two taps and must outrank the last', () {
      final g = Bridge(four, random: Random(10));
      final s = g.bidder!;
      g.play(s, 'level:1');
      expect(g.moves(s).map((m) => m.id), contains('bid:1H'));
      g.play(s, 'bid:1H');
      final n = g.bidder!;
      g.play(n, 'level:1');
      final ids = g.moves(n).map((m) => m.id).toList();
      expect(ids, containsAll(['bid:1S', 'bid:1N', 'back']));
      expect(ids, isNot(contains('bid:1C')));
    });

    test('four passes redeal; declarer plays dummy', () {
      final g = Bridge(four, random: Random(11));
      final dealer = g.dealer;
      for (var i = 0; i < 4; i++) {
        g.play(g.bidder!, 'pass');
      }
      expect(g.dealer, dealer);
      expect(g.auction, isEmpty);
      // Dealer opens 1♠, partner raises to 2♠ after an opponent passes.
      g.play(dealer, 'level:1');
      g.play(dealer, 'bid:1S');
      g.play(g.bidder!, 'pass');
      g.play(g.bidder!, 'level:2');
      g.play(g.bidder!, 'bid:2S');
      for (var i = 0; i < 3; i++) {
        g.play(g.bidder!, 'pass');
      }
      expect(g.declarer, dealer);
      expect(g.trump, Suit.spades);
      expect(g.turn, (dealer + 1) % 4);
      g.play(g.turn, g.moves(g.turn).first.id);
      // Dummy's turn: declarer is asked to play.
      expect(g.turn, g.dummy);
      expect(g.awaiting, [dealer]);
      final m = g.moves(dealer).first;
      expect(m.pile, 'dummy');
      expect(
        g.view(1).piles.firstWhere((p) => p.id == 'dummy').cards,
        hasLength(13),
      );
    });

    test('smart bots beat random ones', () {
      expect(winRate('bridge'), greaterThan(0.75));
    });
  });

  group('Pinochle', () {
    test('48 cards ranked A 10 K Q J 9', () {
      final g = Pinochle(four, random: Random(12));
      expect(g.newDeck(), hasLength(48));
      g.trump = Suit.clubs;
      expect(g.beats(Card.parse('10H'), Card.parse('KH')), isTrue);
      expect(g.beats(Card.parse('AH'), Card.parse('10H')), isTrue);
    });

    test('meld values', () {
      int m(String s, Suit t) => Pinochle.meldValue(cards(s), t);
      expect(m('AS 10S KS QS JS', Suit.spades), 15);
      expect(m('KH QH', Suit.spades), 2);
      expect(m('KH QH', Suit.hearts), 4);
      expect(m('QS JD', Suit.clubs), 4);
      expect(m('QS JD QS JD', Suit.clubs), 30);
      expect(m('AS AH AD AC', Suit.clubs), 10);
      expect(m('9C 9C', Suit.clubs), 2);
      // Run plus an extra royal marriage.
      expect(m('AS 10S KS QS JS KS QS', Suit.spades), 19);
    });

    test('must trump when void', () {
      final g = Pinochle(four, random: Random(13));
      bidAll(g, (s) => g.moves(s).last.id);
      g.trump = Suit.spades;
      final lead = g.turn;
      g.hands[lead]
        ..clear()
        ..add(Card.parse('AH'));
      g.play(lead, 'play:AH');
      final next = g.turn;
      g.hands[next]
        ..clear()
        ..addAll(cards('9S AD'));
      expect(g.legalCards(next), [Card.parse('9S')]);
    });

    test('smart bots beat random ones', () {
      expect(winRate('pinochle'), greaterThan(0.75));
    });
  });
}
