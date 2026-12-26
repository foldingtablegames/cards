import 'dart:math';

import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:test/test.dart';

List<Card> c(String s) => Card.parseList(s);

void main() {
  Cheat game({int seed = 1}) =>
      Cheat(['Ann', 'Bo', 'Cy', 'Dee'], random: Random(seed));

  void give(Cheat g, int seat, String cards) => g.hands[seat]
    ..clear()
    ..addAll(c(cards));

  test('deals the whole deck and starts with Aces', () {
    final g = game();
    expect(g.hands.fold(0, (n, h) => n + h.length), 52);
    expect(g.due, 1);
  });

  test('select up to four cards, then play them as the rank due', () {
    final g = game();
    final s = g.turn;
    give(g, s, 'AH AS 7C 9D KH');
    for (final x in ['AH', 'AS', '7C', '9D']) {
      g.play(s, 'sel:$x');
    }
    expect(g.moves(s).any((m) => m.id.startsWith('sel:')), isFalse);
    g.play(s, 'unsel:9D');
    expect(g.moves(s).any((m) => m.id == 'play'), isTrue);
    g.play(s, 'play');
    expect(g.pile, hasLength(3));
    expect(g.due, 2);
    expect(g.turn, (s + 1) % 4);
    expect(g.open!.honest, isFalse);
  });

  test('calling a lie makes the cheat pick up the pile', () {
    final g = game();
    final s = g.turn, n = (s + 1) % 4;
    give(g, s, 'AH 7C KH');
    g.play(s, 'sel:7C');
    g.play(s, 'play');
    g.play(n, 'call');
    expect(g.hands[s], containsAll(c('7C')));
    expect(g.hands[s], hasLength(3));
    expect(g.pile, isEmpty);
    expect(g.shownHonest, isFalse);
    expect(g.turn, n);
  });

  test('calling an honest play makes the caller pick up', () {
    final g = game();
    final s = g.turn, n = (s + 1) % 4;
    give(g, s, 'AH AC KH');
    final before = g.hands[n].length;
    g.play(s, 'sel:AH');
    g.play(s, 'sel:AC');
    g.play(s, 'play');
    g.play(n, 'call');
    expect(g.hands[n], hasLength(before + 2));
    expect(g.shownHonest, isTrue);
  });

  test('a last play must be accepted or survive a call to win', () {
    final g = game();
    final s = g.turn, n = (s + 1) % 4;
    give(g, s, '7C');
    g.play(s, 'sel:7C');
    g.play(s, 'play');
    expect(g.moves(n).map((m) => m.id), ['call', 'accept']);
    g.play(n, 'call');
    expect(g.winner, isNull);
    expect(g.hands[s], c('7C'));

    final h = game(seed: 2);
    final t = h.turn, u = (t + 1) % 4;
    give(h, t, 'AD');
    h.play(t, 'sel:AD');
    h.play(t, 'play');
    h.play(u, 'accept');
    expect(h.winner, t);
    expect(h.isOver, isTrue);
    expect(h.placements[t], 0);
  });

  test('the bot calls a claim its own hand shows to be false', () {
    final g = game();
    final s = g.turn, n = (s + 1) % 4;
    give(g, s, 'AH 7C 8C KH');
    g.play(s, 'sel:7C');
    g.play(s, 'sel:8C');
    g.play(s, 'play');
    give(g, n, 'AS AC AD 5H');
    expect(const CheatBot().choose(g.view(n), Random(1)), 'call');
  });

  test('the bot plays every card of the rank due', () {
    final g = game();
    final s = g.turn;
    give(g, s, 'AH 7C AS KH');
    var v = g.view(s);
    final picked = <String>[];
    for (var i = 0; i < 5; i++) {
      final m = const CheatBot().choose(v, Random(1));
      if (m == 'play') break;
      picked.add(m);
      g.play(s, m);
      v = g.view(s);
    }
    expect(picked, unorderedEquals(['sel:AH', 'sel:AS']));
  });
}
