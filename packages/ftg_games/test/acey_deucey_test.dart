import 'dart:math';

import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:test/test.dart';

void main() {
  AceyDeucey game({int seed = 1}) =>
      AceyDeucey(['Ann', 'Bo', 'Cy'], random: Random(seed));

  void setPosts(AceyDeucey g, String low, String high, String next) {
    g.low = Card.parse(low);
    g.high = Card.parse(high);
    g.deck.add(Card.parse(next));
  }

  test('everyone antes into the pot', () {
    final g = game();
    expect(g.pot, 3 * AceyDeucey.ante);
    expect(g.chips, everyElement(AceyDeucey.startingChips - AceyDeucey.ante));
  });

  test('a card between the posts wins the bet from the pot', () {
    final g = game();
    final s = g.turn;
    setPosts(g, '3C', 'JD', '7H');
    g.play(s, 'bet:10');
    expect(g.chips[s], 95 + 10);
    expect(g.pot, 15 - 10);
    expect(g.last, [Card.parse('3C'), Card.parse('7H'), Card.parse('JD')]);
  });

  test('a card outside loses the bet; a post loses double', () {
    final g = game();
    final s = g.turn;
    setPosts(g, '3C', 'JD', 'KS');
    g.play(s, 'bet:5');
    expect(g.chips[s], 90);
    expect(g.pot, 20);
    final t = g.turn;
    setPosts(g, '4C', 'QD', 'QS');
    g.play(t, 'bet:5');
    expect(g.chips[t], 85);
    expect(g.pot, 30);
  });

  test('bets are capped by the pot; a narrow gap can only pass', () {
    final g = game();
    final s = g.turn;
    setPosts(g, '2C', 'AD', '7H');
    expect(g.bets, [5, 10, 15]);
    setPosts(g, '8C', '9D', '7H');
    expect(g.moves(s).map((m) => m.id), ['pass']);
    setPosts(g, '8C', '8D', '7H');
    expect(g.moves(s).map((m) => m.id), ['pass']);
  });

  test('an empty pot makes everyone ante again', () {
    final g = game();
    final s = g.turn;
    setPosts(g, '2C', 'AD', '7H');
    g.play(s, 'bet:15');
    expect(g.pot, 3 * AceyDeucey.ante);
    expect(g.chips[s], 95 + 15 - 5);
  });

  test('ends after every player has had their turns', () {
    final g = AceyDeucey(['Ann', 'Bo'], random: Random(2), turnsEach: 2);
    for (var i = 0; i < 4; i++) {
      expect(g.isOver, isFalse);
      g.play(g.turn, 'pass');
    }
    expect(g.isOver, isTrue);
    expect(g.placements, [0, 0]);
  });

  test('the bot bets a wide gap and passes a narrow one', () {
    final g = game();
    const bot = AceyDeuceyBot();
    setPosts(g, '2C', 'KD', '7H');
    expect(bot.choose(g.view(g.turn), Random(1)), startsWith('bet:'));
    setPosts(g, '6C', '9D', '7H');
    expect(bot.choose(g.view(g.turn), Random(1)), 'pass');
  });
}
