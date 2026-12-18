import 'dart:convert';
import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:gin_rummy/engine/engine.dart' as g;
import 'package:test/test.dart';

void main() {
  final def = gameRegistry['gin-rummy']!;

  test('every bot level finishes games from table views', () {
    for (final level in BotLevel.values) {
      for (var seed = 0; seed < 5; seed++) {
        final rng = Random(seed);
        final game = def.create(['A', 'B'], rng);
        playOut(game, (_) => def.bot(level, 0), rng);
        expect(game.isOver, isTrue);
        expect(game.placements..sort(), [0, 1]);
      }
    }
  });

  test('hard beats easy more often than not, playing through views', () {
    var hardWins = 0;
    const n = 30;
    for (var seed = 0; seed < n; seed++) {
      final rng = Random(seed);
      final hardSeat = seed % 2;
      final game = def.create(['A', 'B'], rng);
      playOut(
        game,
        (s) => def.bot(s == hardSeat ? BotLevel.hard : BotLevel.easy, s),
        rng,
      );
      if (game.placements[hardSeat] == 0) hardWins++;
    }
    expect(hardWins, greaterThan(n ~/ 2));
  });

  test('views hide the other hand and the stock', () {
    final game = GinRummy(['A', 'B'], random: Random(3));
    final seat = game.awaiting.single;
    final other = 1 - seat;
    final json = jsonEncode(game.view(seat).toJson());
    final theirs = game.hand.hand(other).map((c) => '"${c.code}"');
    for (final c in theirs) {
      expect(json.contains(c), isFalse, reason: '$c leaked');
    }
    expect(game.view(seat).seats[other].handCount, 10);
  });

  test('knock moves are offered only within the knock limit', () {
    final rng = Random(11);
    for (var i = 0; i < 20; i++) {
      final game = GinRummy(['A', 'B'], random: rng);
      while (!game.isOver) {
        final seat = game.awaiting.first;
        final h = game.hand;
        for (final m in game.moves(seat)) {
          if (!m.id.startsWith('knock:')) continue;
          final c = g.Card.parse(m.id.substring(6));
          expect(h.deadwoodAfterDiscard(c), lessThanOrEqualTo(h.knockLimit));
        }
        game.play(
          seat,
          def.bot(BotLevel.normal, seat).choose(game.view(seat), rng),
        );
      }
    }
  });

  test('both players move on after a hand ends', () {
    final rng = Random(5);
    final game = GinRummy(['A', 'B'], random: rng);
    while (!game.hand.isFinished) {
      final seat = game.awaiting.single;
      game.play(seat, const GinRummyBot().choose(game.view(seat), rng));
    }
    if (game.isOver) return;
    expect(game.awaiting, [0, 1]);
    final hand = game.hand;
    // The finished hand is laid out for both players.
    expect(game.view(0).pile('melds1'), isNotNull);
    game.play(0, 'next');
    expect(game.awaiting, [1]);
    expect(identical(game.hand, hand), isTrue);
    game.play(1, 'next');
    expect(identical(game.hand, hand), isFalse);
    expect(game.awaiting, hasLength(1));
  });

  test('house rules come through options', () {
    final rules = g.GameRules.standard.copyWith(
      straightGin: true,
      targetScore: 50,
    );
    final game = def.start(['A', 'B'], Random(1), options: rules.toJson());
    expect(game, isA<GinRummy>());
    game as GinRummy;
    expect(game.rules, rules);
    expect(game.hand.knockLimit, 0);
    expect(game.events.first, contains('Straight Gin'));
    expect(def.describeOptions!(rules.toJson()), [
      'Straight Gin',
      'play to 50',
    ]);
    // Standard rules when no options are given.
    final plain = def.start(['A', 'B'], Random(1)) as GinRummy;
    expect(plain.rules, g.GameRules.standard);
    expect(describeHouseRules(plain.rules), isEmpty);
  });

  test('house-rule games finish', () {
    final variants = [
      const g.GameRules(oklahoma: true),
      const g.GameRules(knockLimit: 5, aceHighRuns: true),
      const g.GameRules(
        roundTheCorner: true,
        layoffsAllowed: false,
        noImmediateDiscardOfPickup: false,
        dealerRotation: g.DealerRotation.loserDeals,
      ),
    ];
    for (final r in variants) {
      for (var seed = 0; seed < 4; seed++) {
        final rng = Random(seed);
        final game = def.start(['A', 'B'], rng, options: r.toJson());
        playOut(game, (s) => def.bot(BotLevel.hard, s), rng);
        expect(game.isOver, isTrue);
      }
    }
  });

  test('giving up ends the game for the other player', () {
    final game = GinRummy(['A', 'B'], random: Random(2));
    final seat = game.awaiting.single;
    expect(game.moves(seat).map((m) => m.id), contains('resign'));
    game.play(seat, 'resign');
    expect(game.isOver, isTrue);
    expect(game.placements[seat], 1);
    expect(game.placements[1 - seat], 0);
    expect(game.awaiting, isEmpty);
    expect(game.view(seat).status, startsWith('You gave up.'));
    expect(game.view(1 - seat).scores, isNotEmpty);
  });
}
