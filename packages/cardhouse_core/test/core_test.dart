import 'dart:convert';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:test/test.dart';

void main() {
  test('cards parse, print and keep Gin Rummy ids', () {
    for (final c in fullDeck()) {
      expect(Card.parse(c.code), c);
      expect(Card.fromId(c.id), c);
    }
    expect(Card.parse('TD'), const Card(10, Suit.diamonds));
    expect(const Card(1, Suit.spades).code, 'AS');
    expect(const Card(1, Suit.clubs).id, 0);
    expect(const Card(13, Suit.spades).id, 51);
    expect(() => Card.parse('1X'), throwsFormatException);
  });

  test('rankByScore ties share a place', () {
    expect(CardGame.rankByScore([10, 30, 30, 5]), [2, 0, 0, 3]);
    expect(CardGame.rankByScore([10, 30, 30, 5], lowWins: true), [1, 2, 2, 0]);
  });

  test('table views survive JSON', () {
    final v = TableView(
      gameId: 'x',
      you: 0,
      seats: [SeatView(seat: 0, name: 'A', handCount: 2, team: 1)],
      hand: [Card(5, Suit.hearts)],
      piles: [
        PileView(
          id: 'p',
          label: 'P',
          cards: [CardSlot.hidden(), CardSlot(Card(2, Suit.clubs))],
          layout: PileLayout.fan,
          owner: 0,
        ),
      ],
      moves: [MoveOption('m', 'Move', card: '5H', group: 'g')],
      scores: [
        ['a', 'b'],
      ],
      extra: {'k': 1},
    );
    final back = TableView.fromJson(
      jsonDecode(jsonEncode(v.toJson())) as Map<String, Object?>,
    );
    expect(jsonEncode(back.toJson()), jsonEncode(v.toJson()));
    expect(back.piles.single.cards.first.faceUp, isFalse);
  });
}
