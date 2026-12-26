import 'dart:math';

import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:test/test.dart';

List<Card> c(String s) => Card.parseList(s);

void main() {
  SixCardGolf game({int players = 2, int holes = 9, int seed = 1}) =>
      SixCardGolf(
        [for (var i = 0; i < players; i++) 'P$i'],
        random: Random(seed),
        holes: holes,
      );

  void revealAll(SixCardGolf g) {
    for (var s = 0; s < g.playerCount; s++) {
      g.play(s, 'flip:0');
      g.play(s, 'flip:1');
    }
  }

  test('scores cards, with matching columns worth nothing', () {
    expect(SixCardGolf.score(c('AH 2C 3D KS JH QD')), 1 - 2 + 3 + 0 + 20);
    expect(SixCardGolf.score(c('7H 7C 3D 3S KH KD')), 0);
    expect(SixCardGolf.score(c('2H 2C 5D 4S QH JD')), 9 + 20);
  });

  test('deals six face down; everyone turns two up before play', () {
    final g = game(players: 3);
    for (var s = 0; s < 3; s++) {
      expect(g.grids[s], hasLength(6));
      expect(g.flipped(s), 0);
    }
    expect(g.awaiting, [0, 1, 2]);
    expect(g.moves(0).every((m) => m.id.startsWith('flip:')), isTrue);
    revealAll(g);
    expect(g.revealing, isFalse);
    expect(g.awaiting, [g.turn]);
  });

  test('a drawn card can be swapped in or thrown away; a taken one only '
      'swapped', () {
    final g = game();
    revealAll(g);
    final s = g.turn;
    g.play(s, 'take');
    expect(g.moves(s).any((m) => m.id == 'discard'), isFalse);
    final taken = g.held!;
    final out = g.grids[s][4];
    g.play(s, 'swap:4');
    expect(g.grids[s][4], taken);
    expect(g.faceUp[s][4], isTrue);
    expect(g.discard.last, out);
    final t = g.turn;
    expect(t, isNot(s));
    g.play(t, 'draw');
    expect(g.moves(t).any((m) => m.id == 'discard'), isTrue);
    final drawn = g.held!;
    g.play(t, 'discard');
    expect(g.discard.last, drawn);
  });

  test('turning up the last card gives everyone else one more turn', () {
    final g = game(players: 3);
    revealAll(g);
    final s = g.turn;
    for (var k = 2; k < 5; k++) {
      g.faceUp[s][k] = true;
    }
    g.play(s, 'draw');
    g.play(s, 'swap:5');
    expect(g.finisher, s);
    for (var i = 0; i < 2; i++) {
      expect(g.betweenHoles, isFalse);
      g.play(g.turn, 'draw');
      g.play(g.turn, 'discard');
    }
    expect(g.betweenHoles, isTrue);
    expect(g.history, hasLength(1));
    expect(g.faceUp.every((f) => f.every((u) => u)), isTrue);
  });

  test('the game ends after the last hole; lowest total wins', () {
    final g = game(holes: 1);
    revealAll(g);
    final s = g.turn;
    g.grids[s]
      ..clear()
      ..addAll(c('KH KS 2C 2D 5H 5S'));
    final o = 1 - s;
    g.grids[o]
      ..clear()
      ..addAll(c('QH JS 9C 8D 5H 4S'));
    for (var k = 0; k < 6; k++) {
      g.faceUp[s][k] = k != 5;
    }
    g.play(s, 'draw');
    g.held = Card.parse('5D');
    g.play(s, 'swap:5');
    g.play(o, 'draw');
    g.play(o, 'discard');
    expect(g.betweenHoles, isTrue);
    expect(g.totals[s], 0);
    g.play(0, 'next');
    g.play(1, 'next');
    expect(g.isOver, isTrue);
    expect(g.placements[s], 0);
    expect(g.placements[o], 1);
  });

  test('others see only face-up cards, and a drawn card only its drawer', () {
    final g = game();
    revealAll(g);
    final s = g.turn, o = 1 - s;
    g.play(s, 'draw');
    expect(g.view(s).pile('held')!.cards.single.faceUp, isTrue);
    expect(g.view(o).pile('held')!.cards.single.faceUp, isFalse);
    final mine = g.view(o).pile('grid-$s')!.cards;
    expect(mine.where((x) => x.faceUp), hasLength(2));
  });
}
