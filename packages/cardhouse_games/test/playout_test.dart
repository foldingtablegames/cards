import 'dart:convert';
import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:test/test.dart';

void main() {
  for (final def in gameRegistry.values) {
    group(def.info.name, () {
      for (
        var players = def.info.minPlayers;
        players <= def.info.maxPlayers;
        players++
      ) {
        test('$players players finish with random and smart bots', () {
          for (
            var seed = 0;
            seed < (def.id == 'texas-holdem' ? 3 : 20);
            seed++
          ) {
            final rng = Random(seed);
            final names = [for (var i = 0; i < players; i++) 'P$i'];
            final game = def.create(names, rng);
            playOut(
              game,
              (s) => s.isEven ? def.bot(BotLevel.normal, s) : const RandomBot(),
              rng,
            );
            expect(game.isOver, isTrue);
            final p = game.placements;
            expect(p, hasLength(players));
            expect(p, contains(0));
            expect(p.every((x) => x >= 0 && x < players), isTrue);
          }
        });
      }

      test('views survive a JSON round trip', () {
        final rng = Random(7);
        final names = [for (var i = 0; i < def.info.defaultPlayers; i++) 'P$i'];
        final game = def.create(names, rng);
        for (var step = 0; step < 30 && !game.isOver; step++) {
          final seat = game.awaiting.first;
          final v = game.view(seat);
          final back = TableView.fromJson(
            jsonDecode(jsonEncode(v.toJson())) as Map<String, Object?>,
          );
          expect(jsonEncode(back.toJson()), jsonEncode(v.toJson()));
          game.play(seat, const RandomBot().choose(back, rng));
        }
      });
    });
  }
}
