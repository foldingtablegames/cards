import 'dart:convert';
import 'dart:math';

import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:test/test.dart';

List<Card> c(String s) => Card.parseList(s);

/// Puts [order] on top of the deck, drawn first to last, over enough other
/// cards that the deal doesn't reshuffle.
void stack(Blackjack g, String order) {
  g.shoe
    ..clear()
    ..addAll(fullDeck())
    ..addAll(c(order).reversed);
}

void main() {
  group('Blackjack totals', () {
    test('Aces count 11 unless that busts', () {
      expect(Blackjack.total(c('AS KD')), 21);
      expect(Blackjack.total(c('AS 6D')), 17);
      expect(Blackjack.isSoft(c('AS 6D')), isTrue);
      expect(Blackjack.total(c('AS 6D 9C')), 16);
      expect(Blackjack.isSoft(c('AS 6D 9C')), isFalse);
      expect(Blackjack.total(c('AS AD 9C')), 21);
      expect(Blackjack.total(c('KS QD 5C')), 25);
    });

    test('the dealer stands on soft 17 and hits 16', () {
      expect(Blackjack.dealerHits(c('AS 6D')), isFalse);
      expect(Blackjack.dealerHits(c('10S 6D')), isTrue);
      expect(Blackjack.dealerHits(c('10S 7D')), isFalse);
    });

    test('blackjack pays 3 to 2, a win pays even money', () {
      final bj = BlackjackHand(20, cards: c('AS KD'));
      expect(Blackjack.payout(bj, dealerTotal: 20, dealerBlackjack: false), 50);
      expect(Blackjack.payout(bj, dealerTotal: 21, dealerBlackjack: true), 20);
      final split21 = BlackjackHand(20, cards: c('AS KD'), fromSplit: true);
      expect(split21.blackjack, isFalse);
      expect(
        Blackjack.payout(split21, dealerTotal: 20, dealerBlackjack: false),
        40,
      );
      final h = BlackjackHand(20, cards: c('10S 8D'));
      expect(Blackjack.payout(h, dealerTotal: 22, dealerBlackjack: false), 40);
      expect(Blackjack.payout(h, dealerTotal: 18, dealerBlackjack: false), 20);
      expect(Blackjack.payout(h, dealerTotal: 19, dealerBlackjack: false), 0);
      expect(Blackjack.payout(h, dealerTotal: 21, dealerBlackjack: true), 0);
      final bust = BlackjackHand(20, cards: c('10S 8D 5C'));
      expect(
        Blackjack.payout(bust, dealerTotal: 22, dealerBlackjack: false),
        0,
      );
    });
  });

  group('Blackjack rounds', () {
    test('everyone bets at once, then the deal starts', () {
      final g = Blackjack(['A', 'B', 'C'], random: Random(1));
      expect(g.awaiting, [0, 1, 2]);
      expect(g.moves(0).map((m) => m.id), [
        'bet:10',
        'bet:20',
        'bet:50',
        'bet:100',
      ]);
      g.play(1, 'bet:20');
      expect(g.awaiting, [0, 2]);
      g.play(0, 'bet:10');
      g.play(2, 'bet:50');
      expect(g.betting, isFalse);
      expect(g.chips, [990, 980, 950]);
    });

    test('standing beats a dealer who busts', () {
      final g = Blackjack(['A'], random: Random(1));
      // You get 10 and 8, the dealer 10 and 6 and then draws a King.
      stack(g, '10S 10H 8C 6D KD');
      g.play(0, 'bet:20');
      expect(g.view(0).pile('dealer')!.cards[1].faceUp, isFalse);
      g.play(0, 'stand');
      expect(g.chips[0], 1020);
      expect(g.lastResult[0], 'Won 20');
      expect(g.round, 2);
      expect(g.betting, isTrue);
    });

    test('a natural is paid 3 to 2 at once', () {
      final g = Blackjack(['A'], random: Random(1));
      stack(g, 'AS 9H KC 7D');
      g.play(0, 'bet:20');
      expect(g.chips[0], 1030);
      expect(g.betting, isTrue);
    });

    test('the dealer checks for blackjack and takes the bets', () {
      final g = Blackjack(['A', 'B'], random: Random(1));
      stack(g, '10S AS AH 9C KD 10D');
      g.play(0, 'bet:20');
      g.play(1, 'bet:20');
      // A has 10-9 and loses; B has A-K and pushes.
      expect(g.chips, [980, 1000]);
      expect(g.holeShown, isTrue);
      expect(g.round, 2);
    });

    test('doubling takes one card and doubles the bet', () {
      final g = Blackjack(['A'], random: Random(1));
      stack(g, '6S 10H 5C 7D KD 10C');
      g.play(0, 'bet:20');
      expect(g.moves(0).map((m) => m.id), contains('double'));
      g.play(0, 'double');
      // 21 against the dealer's 17.
      expect(g.chips[0], 1040);
    });

    test('splitting makes two hands with a bet each', () {
      final g = Blackjack(['A'], random: Random(1));
      // Eights split; each gets a card (3 and 10). The dealer has 10 and 7.
      stack(g, '8S 10H 8C 7D 3C 10C');
      g.play(0, 'bet:20');
      expect(g.moves(0).map((m) => m.id), contains('split'));
      g.play(0, 'split');
      expect(g.hands[0], hasLength(2));
      expect(g.chips[0], 960);
      expect(g.turnHand, 0);
      // 11 on the first hand: double it, drawing a 9 for 20.
      stack(g, '9D');
      g.play(0, 'double');
      expect(g.turnHand, 1);
      g.play(0, 'stand');
      // 20 (doubled, 40) wins against 17; 18 wins: +40 +20.
      expect(g.chips[0], 1060);
    });

    test('split Aces take one card each', () {
      final g = Blackjack(['A'], random: Random(1));
      stack(g, 'AS 10H AC 7D KC 5C');
      g.play(0, 'bet:20');
      g.play(0, 'split');
      // Both hands are done at once: 21 and 16 against the dealer's 17.
      expect(g.betting, isTrue);
      expect(g.chips[0], 1000);
      expect(g.lastResult[0], 'Push');
    });

    test('the game ends after the last hand; most chips wins', () {
      final g = Blackjack(['A', 'B'], random: Random(4), rounds: 1);
      stack(g, '10S 9S 10H 10C 10D 8C');
      g.play(0, 'bet:50');
      g.play(1, 'bet:10');
      g.play(0, 'stand');
      g.play(1, 'stand');
      // A's 20 beats 18; B's 19 does too.
      expect(g.isOver, isTrue);
      expect(g.chips, [1050, 1010]);
      expect(g.placements, [0, 1]);
      expect(g.view(0).scores, hasLength(3));
    });

    test('the hole card stays hidden in what players are sent', () {
      final g = Blackjack(['A', 'B'], random: Random(1));
      stack(g, '10S 9S QH 8C 5D 7C');
      g.play(0, 'bet:10');
      g.play(1, 'bet:10');
      final json = jsonEncode(g.view(1).toJson());
      // The dealer's second card is the 7 of clubs.
      expect(json, isNot(contains('"7C"')));
      expect(g.view(1).extra.containsKey('dealerTotal'), isFalse);
    });
  });

  group('Blackjack house rules', () {
    Blackjack withRules(Map<String, Object?> o, {int players = 1}) =>
        Blackjack.fromOptions(
          [for (var i = 0; i < players; i++) 'P$i'],
          Random(1),
          o,
        );

    /// Plays one round: everyone bets 10 and stands.
    void round(Blackjack g) {
      for (final s in List.of(g.awaiting)) {
        g.play(s, 'bet:10');
      }
      while (!g.betting && !g.isOver) {
        final s = g.awaiting.first;
        g.play(s, 'stand');
      }
    }

    test('a shoe of several decks', () {
      final g = withRules({'decks': 6});
      expect(g.decks, 6);
      expect(g.shoe, hasLength(312));
      expect(g.shoe.where((c) => c == Card.parse('7H')), hasLength(6));
      expect(g.options, {'decks': 6});
    });

    test('refuses house rules out of range', () {
      expect(() => withRules({'decks': 3}), throwsArgumentError);
      expect(() => withRules({'decks': '6'}), throwsArgumentError);
      expect(() => withRules({'shuffle': 'never'}), throwsArgumentError);
    });

    test('shuffling every hand puts every card back before each deal', () {
      final g = withRules({'decks': 2, 'shuffle': 'everyHand'}, players: 2);
      for (var i = 0; i < 4; i++) {
        round(g);
        for (final s in List.of(g.awaiting)) {
          g.play(s, 'bet:10');
        }
        expect(g.discards, isEmpty, reason: 'round ${i + 2}');
        while (!g.betting && !g.isOver) {
          g.play(g.awaiting.first, 'stand');
        }
      }
    });

    test('the cut card shuffles three quarters of the way through', () {
      final g = Blackjack(
        ['A', 'B', 'C'],
        random: Random(1),
        decks: 2,
        shuffle: BlackjackShuffle.cutCard,
        rounds: 30,
      );
      var shuffled = false;
      for (var i = 0; i < 29 && !g.isOver; i++) {
        final before = g.discards.length;
        round(g);
        if (g.discards.length < before) {
          // The table's cards join the discards before the deal.
          expect(before, greaterThanOrEqualTo(60));
          shuffled = true;
        }
      }
      expect(shuffled, isTrue);
    });

    test('names the rules that differ from standard', () {
      expect(Blackjack.describeOptions(const {}), isEmpty);
      expect(
        Blackjack.describeOptions(const {'decks': 6, 'shuffle': 'cutCard'}),
        ['6 decks', 'shuffled at the cut card'],
      );
      expect(gameRegistry['blackjack']!.hasOptions, isTrue);
    });
  });

  group('Blackjack computer players', () {
    test('basic strategy', () {
      String move(String hand, int up) =>
          BlackjackBot.basicStrategy(c(hand), up);
      expect(move('8S 8D', 10), 'split');
      expect(move('10S 10D', 6), 'stand');
      expect(move('6S 5D', 6), 'double');
      expect(move('10S 6D', 10), 'hit');
      expect(move('10S 6D', 5), 'stand');
      expect(move('10S 2D', 3), 'hit');
      expect(move('AS 7D', 4), 'double');
      expect(move('AS 7D', 9), 'hit');
      expect(move('AS 7D', 7), 'stand');
      expect(BlackjackBot.basicStrategy(c('6S 5D 2C'), 6), 'stand');
    });

    test('basic strategy stays close to break-even', () {
      double average(BotLevel level) {
        var total = 0;
        for (var seed = 0; seed < 300; seed++) {
          final rng = Random(seed);
          final g = Blackjack(['P'], random: rng);
          playOut(g, (_) => BlackjackBot(level), rng);
          total += g.chips[0];
        }
        return total / 300;
      }

      // Ten flat bets of 20 against a small house edge.
      final normal = average(BotLevel.normal);
      expect(normal, greaterThan(900));
      expect(normal, lessThan(1100));
    });
  });
}
