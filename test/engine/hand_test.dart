import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gin_rummy/engine/engine.dart';

List<Card> c(String s) => Card.parseList(s);
Card k(String s) => Card.parse(s);

/// Builds a deck so player 1 (non-dealer when dealer is 0) gets [nonDealer],
/// player 0 gets [dealer], [upcard] starts the discard pile and [stockTop]
/// are the next cards drawn from the stock, in order.
List<Card> stacked(
  String nonDealer,
  String dealer,
  String upcard, [
  String stockTop = '',
]) {
  final nd = c(nonDealer), d = c(dealer), up = k(upcard), st = c(stockTop);
  final used = {...nd, ...d, up, ...st};
  expect(
    used.length,
    nd.length + d.length + 1 + st.length,
    reason: 'duplicate card in stacked deck',
  );
  final rest = fullDeck().where((x) => !used.contains(x)).toList();
  final top = <Card>[];
  for (var i = 0; i < 10; i++) {
    top
      ..add(nd[i])
      ..add(d[i]);
  }
  top.add(up);
  top.addAll(st);
  return [...rest, ...top.reversed];
}

GinHand dealStacked(
  String nonDealer,
  String dealer,
  String upcard, {
  String stock = '',
  GameRules rules = GameRules.standard,
}) => GinHand.deal(
  rules: rules,
  dealer: 0,
  deck: stacked(nonDealer, dealer, upcard, stock),
);

void main() {
  group('deal', () {
    test('deals 10 cards each, one upcard, 31 in stock', () {
      final h = GinHand.deal(
        rules: GameRules.standard,
        dealer: 0,
        random: Random(1),
      );
      expect(h.hand(0).length, 10);
      expect(h.hand(1).length, 10);
      expect(h.discardPile.length, 1);
      expect(h.stockCount, 31);
      expect(h.currentPlayer, 1);
      expect(h.phase, HandPhase.upcardOffer);
      final all = {...h.hand(0), ...h.hand(1), ...h.discardPile};
      expect(all.length, 21);
    });
    test('stacked deck helper puts cards where expected', () {
      final h = dealStacked(
        'AS 2S 3S 4S 5S 6S 7S 8S 9S 10S',
        'AH 2H 3H 4H 5H 6H 7H 8H 9H 10H',
        'KC',
        stock: 'QC JC',
      );
      expect(h.hand(1).toSet(), c('AS 2S 3S 4S 5S 6S 7S 8S 9S 10S').toSet());
      expect(h.topDiscard, k('KC'));
    });
  });

  group('turn flow', () {
    test('both pass upcard, then non-dealer must draw from stock', () {
      final h = dealStacked(
        'AS 2S 3S 4S 5S 6S 7S 8S 9S 10S',
        'AH 2H 3H 4H 5H 6H 7H 8H 9H 10H',
        'KC',
        stock: 'QC',
      );
      h.passUpcard(1);
      expect(h.currentPlayer, 0);
      h.passUpcard(0);
      expect(h.currentPlayer, 1);
      expect(h.phase, HandPhase.draw);
      expect(h.canDrawDiscard, isFalse);
      expect(() => h.drawFromDiscard(1), throwsA(isA<IllegalMoveError>()));
      h.drawFromStock(1);
      expect(h.hand(1), contains(k('QC')));
      h.discard(1, k('QC'));
      expect(h.currentPlayer, 0);
      expect(h.canDrawDiscard, isTrue);
    });
    test('taking the upcard, cannot discard it straight back', () {
      final h = dealStacked(
        'AS 2S 3S 4S 5S 6S 7S 8S 9S 10S',
        'AH 2H 3H 4H 5H 6H 7H 8H 9H 10H',
        'KC',
      );
      h.takeUpcard(1);
      expect(h.legalDiscards(), isNot(contains(k('KC'))));
      expect(() => h.discard(1, k('KC')), throwsA(isA<IllegalMoveError>()));
      h.discard(1, k('10S'));
      expect(h.currentPlayer, 0);
    });
    test('pickup restriction can be turned off', () {
      final h = dealStacked(
        'AS 2S 3S 4S 5S 6S 7S 8S 9S 10S',
        'AH 2H 3H 4H 5H 6H 7H 8H 9H 10H',
        'KC',
        rules: const GameRules(noImmediateDiscardOfPickup: false),
      );
      h.takeUpcard(1);
      h.discard(1, k('KC'));
      expect(h.topDiscard, k('KC'));
    });
    test('wrong player or phase is rejected', () {
      final h = dealStacked(
        'AS 2S 3S 4S 5S 6S 7S 8S 9S 10S',
        'AH 2H 3H 4H 5H 6H 7H 8H 9H 10H',
        'KC',
      );
      expect(() => h.takeUpcard(0), throwsA(isA<IllegalMoveError>()));
      expect(() => h.drawFromStock(1), throwsA(isA<IllegalMoveError>()));
    });
    test('dead hand when stock reaches two cards', () {
      final h = GinHand.deal(
        rules: GameRules.standard,
        dealer: 0,
        random: Random(7),
      );
      h.passUpcard(1);
      h.passUpcard(0);
      while (!h.isFinished) {
        final p = h.currentPlayer;
        h.drawFromStock(p);
        // Discard the drawn card so nobody improves.
        h.discard(p, h.hand(p).last);
      }
      expect(h.result!.ending, HandEnding.deadHand);
      expect(h.result!.winner, isNull);
      expect(h.stockCount, 2);
    });
  });

  group('scoring', () {
    // Non-dealer (1) draws 4S and knocks.
    const knockerHand = 'AS 2S 3S 7H 7D 7C 9C 9D 2H KS';
    test('knock: knocker scores the difference', () {
      final h = dealStacked(
        knockerHand,
        'QH QD JC JS 10H 10D 8S 6C 5D 4C',
        'KD',
        stock: '4S',
      );
      h.passUpcard(1);
      h.passUpcard(0);
      h.drawFromStock(1);
      // Melds AS-4S, 7s; deadwood 9C 9D 2H = 20 after discarding KS: too high.
      expect(h.canKnockWith(k('KS')), isFalse);
      expect(() => h.knock(1, k('KS')), throwsA(isA<IllegalMoveError>()));
    });
    test('knock with lay-offs and correct points', () {
      // Knocker: AS 2S 3S 4S | 7H 7D 7C | 2H 3D 4C (deadwood 9), draws KS
      final h = dealStacked(
        'AS 2S 3S 7H 7D 7C 2H 3D 4C QC',
        'QH QD JC JS 10H 10D 8S 6C 5D 5S',
        'KD',
        stock: '4S',
      );
      h.passUpcard(1);
      h.passUpcard(0);
      h.drawFromStock(1);
      expect(h.canKnockWith(k('QC')), isTrue);
      h.knock(1, k('QC'));
      final r = h.result!;
      expect(r.ending, HandEnding.knock);
      expect(r.winner, 1);
      expect(r.analyses[1].deadwoodValue, 9);
      // Defender lays off 5S on the spade run. Deadwood:
      // QH QD JC JS 10H 10D 8S 6C 5D = 10*6 + 8 + 6 + 5 = 79
      expect(r.layoffs.map((l) => l.card), [k('5S')]);
      expect(r.analyses[0].deadwoodValue, 79);
      expect(r.points, 70);
    });
    test('knock where defender has nothing to lay off', () {
      final h = dealStacked(
        'AS 2S 3S 7S 7D 7C 2H 3D 4C QC',
        '5H 6H 8H 9H JD JC JH AH AD 3H',
        'KD',
        stock: '4S',
      );
      h.passUpcard(1);
      h.passUpcard(0);
      h.drawFromStock(1);
      h.knock(1, k('QC'));
      final r = h.result!;
      // Defender melds JD JC JH; deadwood 5H 6H 8H 9H AH AD 3H. Lays off
      // nothing on AS-4S or 7s (7H is not held). Deadwood = 5+6+8+9+1+1+3=33.
      expect(r.ending, HandEnding.knock);
      expect(r.points, 33 - 9);
    });
    test('knock wins by a narrow margin', () {
      final h = dealStacked(
        'AS 2S 3S 7S 7D 7C 2H 3D 4C QC',
        '5H 6H 7H 8H JD JC JH AH AD 10C',
        'KD',
        stock: '4S',
      );
      h.passUpcard(1);
      h.passUpcard(0);
      h.drawFromStock(1);
      h.knock(1, k('QC'));
      final r = h.result!;
      // Defender: run 5H-8H, set of Jacks; deadwood AH AD 10C = 12 > 9.
      expect(r.ending, HandEnding.knock);
      expect(r.points, 3);
    });
    test('undercut on equal or lower deadwood', () {
      final h = dealStacked(
        'AS 2S 3S 7S 7D 7C 2H 3D 4C QC',
        '5H 6H 7H 8H JD JC JH AH AD 5S',
        'KD',
        stock: '4S',
      );
      h.passUpcard(1);
      h.passUpcard(0);
      h.drawFromStock(1);
      h.knock(1, k('QC'));
      final r = h.result!;
      // Defender lays off 5S on AS-4S; deadwood AH AD = 2 vs knocker 9.
      expect(r.ending, HandEnding.undercut);
      expect(r.winner, 0);
      expect(r.points, 9 - 2 + 25);
    });
    test('gin: bonus plus defender deadwood, no lay-offs', () {
      final h = dealStacked(
        'AS 2S 3S 7S 7D 7C 2H 3H 4H QC',
        '5H 6H 7H 8H JD JC JH AH AD 5S',
        'KD',
        stock: '4S',
      );
      h.passUpcard(1);
      h.passUpcard(0);
      h.drawFromStock(1);
      h.knock(1, k('QC'));
      final r = h.result!;
      expect(r.ending, HandEnding.gin);
      expect(r.layoffs, isEmpty);
      // Defender deadwood AH AD 5S = 7 (5S cannot be laid off on gin).
      expect(r.points, 25 + 7);
    });
    test('big gin', () {
      final h = dealStacked(
        'AS 2S 3S 7S 7D 7C 2H 3H 4H 5H',
        'QH QD JC JS 10H 10D 8S 6C 5D 4C',
        'KD',
        stock: '4S',
      );
      h.passUpcard(1);
      h.passUpcard(0);
      h.drawFromStock(1);
      expect(h.canDeclareBigGin, isTrue);
      h.declareBigGin(1);
      final r = h.result!;
      expect(r.ending, HandEnding.bigGin);
      // Defender deadwood: 6 face/tens + 8 + 6 + 5 + 4 = 83.
      expect(r.points, 31 + 83);
    });
  });

  group('house rules', () {
    test('straight gin forbids knocking', () {
      final h = dealStacked(
        'AS 2S 3S 7H 7D 7C 2H 3D 4C QC',
        'QH QD JC JS 10H 10D 8S 6C 5D 5S',
        'KD',
        stock: '4S',
        rules: const GameRules(straightGin: true),
      );
      h.passUpcard(1);
      h.passUpcard(0);
      h.drawFromStock(1);
      expect(h.knockLimit, 0);
      expect(h.canKnockWith(k('QC')), isFalse);
    });
    test('oklahoma: upcard sets limit, spade doubles', () {
      final h = dealStacked(
        'AS 2S 3S 7H 7D 7C 2H 3D 4C QC',
        'QH QD JC JS 10H 10D 8C 6C 5D 5S',
        '8S',
        stock: '4S',
        rules: const GameRules(oklahoma: true),
      );
      expect(h.knockLimit, 8);
      expect(h.multiplier, 2);
      h.passUpcard(1);
      h.passUpcard(0);
      h.drawFromStock(1);
      // Deadwood 9 > 8.
      expect(h.canKnockWith(k('QC')), isFalse);
    });
    test('oklahoma ace upcard means gin only', () {
      final h = dealStacked(
        '2S 3S 4S 7H 7D 7C 2H 3D 4C QC',
        'QH QD JC JS 10H 10D 8C 6C 5D 5S',
        'AH',
        rules: const GameRules(oklahoma: true),
      );
      expect(h.knockLimit, 0);
      expect(h.multiplier, 1);
    });
    test('custom knock limit', () {
      final h = dealStacked(
        'AS 2S 3S 7H 7D 7C 2H 3D 4C QC',
        'QH QD JC JS 10H 10D 8S 6C 5D 5S',
        'KD',
        stock: '4S',
        rules: const GameRules(knockLimit: 5),
      );
      h.passUpcard(1);
      h.passUpcard(0);
      h.drawFromStock(1);
      expect(h.canKnockWith(k('QC')), isFalse);
    });
  });

  group('match', () {
    test('plays random matches to completion with consistent totals', () {
      for (var seed = 0; seed < 20; seed++) {
        final rng = Random(seed);
        final m = GinMatch(random: Random(seed));
        var guard = 0;
        while (true) {
          final h = m.currentHand;
          while (!h.isFinished) {
            final p = h.currentPlayer;
            switch (h.phase) {
              case HandPhase.upcardOffer:
                h.passUpcard(p);
              case HandPhase.draw:
                if (h.canDrawDiscard && rng.nextBool()) {
                  h.drawFromDiscard(p);
                } else {
                  h.drawFromStock(p);
                }
              case HandPhase.discard:
                if (h.canDeclareBigGin) {
                  h.declareBigGin(p);
                  break;
                }
                final options = h.legalDiscards();
                options.sort(
                  (a, b) =>
                      h.deadwoodAfterDiscard(a) - h.deadwoodAfterDiscard(b),
                );
                final best = options.first;
                if (h.canKnockWith(best)) {
                  h.knock(p, best);
                } else {
                  h.discard(p, best);
                }
              case HandPhase.finished:
                break;
            }
          }
          if (!m.nextHand()) break;
          expect(++guard, lessThan(200));
        }
        expect(m.isOver, isTrue);
        final s = m.summary();
        expect(m.scores[s.winner], greaterThanOrEqualTo(100));
        expect(
          m.history.where((r) => r.winner != null).length,
          m.handsWon[0] + m.handsWon[1],
        );
      }
    });
    test('summary bonuses and shutout', () {
      final m = GinMatch(random: Random(1));
      m.scores[0] = 110;
      m.handsWon[0] = 3;
      final s = m.summary();
      expect(s.winner, 0);
      expect(s.shutout, isTrue);
      expect(s.totals[0], (110 + 3 * 25 + 100) * 2);
      expect(s.totals[1], 0);
    });
    test('dealer rotation', () {
      final m = GinMatch(
        rules: const GameRules(dealerRotation: DealerRotation.alternate),
        random: Random(3),
      );
      expect(m.dealer, 0);
    });
  });
}
