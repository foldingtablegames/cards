import 'package:flutter_test/flutter_test.dart';
import 'package:gin_rummy/engine/engine.dart';

List<Card> c(String s) => Card.parseList(s);
const std = GameRules.standard;

void main() {
  group('Card', () {
    test('parses and values', () {
      expect(Card.parse('AS').value, 1);
      expect(Card.parse('10H').value, 10);
      expect(Card.parse('TD').rank, 10);
      expect(Card.parse('KC').value, 10);
      expect(Card.parse('7d').toString(), '7♦');
    });
    test('ids round trip and deck is complete', () {
      final deck = fullDeck();
      expect(deck.toSet().length, 52);
      for (final card in deck) {
        expect(Card.fromId(card.id), card);
      }
    });
  });

  group('validity', () {
    test('sets', () {
      expect(isValidSet(c('7S 7H 7D')), isTrue);
      expect(isValidSet(c('7S 7H 7D 7C')), isTrue);
      expect(isValidSet(c('7S 7H')), isFalse);
      expect(isValidSet(c('7S 7H 8D')), isFalse);
    });
    test('runs, standard ace low only', () {
      expect(isValidRun(c('AS 2S 3S'), std), isTrue);
      expect(isValidRun(c('5H 3H 4H 6H'), std), isTrue);
      expect(isValidRun(c('QS KS AS'), std), isFalse);
      expect(isValidRun(c('KS AS 2S'), std), isFalse);
      expect(isValidRun(c('3S 4S 6S'), std), isFalse);
      expect(isValidRun(c('3S 4S 5H'), std), isFalse);
    });
    test('ace high and round the corner', () {
      final hi = std.copyWith(aceHighRuns: true);
      expect(isValidRun(c('QS KS AS'), hi), isTrue);
      expect(isValidRun(c('KS AS 2S'), hi), isFalse);
      final rtc = std.copyWith(roundTheCorner: true);
      expect(isValidRun(c('KS AS 2S'), rtc), isTrue);
      expect(orderRun(c('2S KS AS'), rtc), c('KS AS 2S'));
    });
  });

  group('analyzeHand', () {
    test('gin hand', () {
      final a = analyzeHand(c('AS 2S 3S 4S 7H 7D 7C KH KD KC'), std);
      expect(a.isGin, isTrue);
      expect(a.melds.length, 3);
    });
    test('chooses lowest deadwood when a card fits a set and a run', () {
      // 5H can go in 5s set or 3-4-5-6 hearts run. Best: run 3H-6H plus
      // set 5S 5D 5C, leaving 2C 9C KD (21).
      final a = analyzeHand(c('3H 4H 5H 6H 5S 5D 5C 9C KD 2C'), std);
      expect(a.deadwoodValue, 21);
      expect(a.deadwood, c('2C 9C KD'));
    });
    test('splits four-of-a-kind to make a run', () {
      // 8S 8H 8D 8C + 9S 10S: best is 8S-9S-10S run plus 8H 8D 8C set.
      final a = analyzeHand(c('8S 8H 8D 8C 9S 10S KD QH JC AC'), std);
      expect(a.deadwoodValue, 31);
      expect(a.melds.length, 2);
    });
    test('no melds', () {
      final a = analyzeHand(c('AS 3H 5D 7C 9S JH KD 2C 4S 6H'), std);
      expect(a.melds, isEmpty);
      expect(a.deadwoodValue, 1 + 3 + 5 + 7 + 9 + 10 + 10 + 2 + 4 + 6);
    });
    test('long run versus two sets', () {
      final a = analyzeHand(c('4D 5D 6D 7D 8D 4C 4H 8S 8C 2H'), std);
      // Option A: run 4D-8D, deadwood 4C 4H 8S 8C 2H = 26.
      // Option B: 4s set + 8s set + run 5D 6D 7D, deadwood 2H = 2.
      expect(a.deadwoodValue, 2);
    });
  });

  group('resolveDefender lay-offs', () {
    test('lays off on runs and sets, including chains', () {
      final knocker = analyzeHand(c('5H 6H 7H 9S 9D 9C AS 2D 3C 4C'), std);
      expect(knocker.melds.length, 2);
      // Defender lays off 4H and 8H on the 5H-7H run; 9H fits either the
      // run (after 8H) or as the fourth 9.
      final d = resolveDefender(
        c('4H 8H 9H KS KD 2S 3S JD QC 10C'),
        knocker.melds,
        std,
      );
      expect(d.layoffs.map((l) => l.card).toSet(), c('4H 8H 9H').toSet());
      expect(d.deadwoodValue, 10 + 10 + 2 + 3 + 10 + 10 + 10);
    });
    test('prefers keeping own meld when that is better', () {
      final knocker = analyzeHand(c('5H 6H 7H 2S 2D 2C KS QS JS 3D'), std);
      final d = resolveDefender(
        c('8H 8S 8D 9C 10C JC AH AD 4C 6C'),
        knocker.melds,
        std,
      );
      // 8H could extend the 5H-7H run, but keeping the 8s set leaves less
      // deadwood.
      expect(
        d.analysis.melds.any((m) => m.cards.contains(Card.parse('8H'))),
        isTrue,
      );
    });
    test('no lay-offs when disabled', () {
      final knocker = analyzeHand(c('5H 6H 7H 9S 9D 9C AS 2D 3C 4C'), std);
      final d = resolveDefender(
        c('8H KS KD 2S 3S JD QC 10C 4S 6D'),
        knocker.melds,
        std,
        allowLayoffs: false,
      );
      expect(d.layoffs, isEmpty);
    });
  });
}
