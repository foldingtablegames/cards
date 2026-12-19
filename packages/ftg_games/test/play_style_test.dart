import 'dart:math';

import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:test/test.dart';

void main() {
  group('play styles file', () {
    test('the built-in file reads cleanly', () {
      final b = PlayStyleBook.builtIn;
      expect(b.warnings, isEmpty);
      expect(b.styles.keys, [
        'shark',
        'rock',
        'calculator',
        'maniac',
        'fish',
        'trapper',
        'gambler',
      ]);
      expect(b.rotation, b.styles.keys.toList());
      expect(b.styles['rock']!.name, 'Rock');
      expect(b.styles['rock']!.tightness, 0.85);
    });

    test('every attribute is documented in the file header', () {
      for (final a in playStyleAttributes) {
        expect(defaultPlayStylesConf, contains('#     ${a.key}'));
        expect(playStyleCategories, contains(a.category));
      }
    });

    test('based_on starts from an earlier style', () {
      final trapper = PlayStyleBook.builtIn.styles['trapper']!;
      final calc = PlayStyleBook.builtIn.styles['calculator']!;
      expect(trapper.slowPlay, 0.85);
      expect(trapper.tightness, calc.tightness);
      expect(trapper.betSize, calc.betSize);
    });

    test('missing attributes are neutral, bad ones warn and are clamped', () {
      final b = PlayStyleBook.parse('''
[style a]
betting.aggression = 1.7   # too high
bluffing.bluff = lots
made.up = 0.3
[style b]
based_on = nobody
[mystery]
stray line
[table]
rotation = b, ghost, a
speed = fast
''');
      final a = b.styles['a']!;
      expect(a.aggression, 1.0);
      expect(a.bluff, 0.5);
      expect(a.tightness, 0.5);
      expect(a.name, 'a');
      expect(b.rotation, ['b', 'a']);
      final w = b.warnings.join('\n');
      expect(w, contains('Line 2'));
      expect(w, contains('needs a number'));
      expect(w, contains('unknown attribute "made.up"'));
      expect(w, contains('based_on "nobody"'));
      expect(w, contains('unknown section'));
      expect(w, contains('ghost'));
      expect(w, contains('speed'));
    });

    test('a file with no styles falls back to the built-in ones', () {
      final b = PlayStyleBook.parse('# nothing here\n');
      expect(b.styles.keys, PlayStyleBook.builtIn.styles.keys);
      expect(b.warnings, isNotEmpty);
    });

    test('writing a book out and reading it back gives the same styles', () {
      final b = PlayStyleBook.builtIn;
      final back = PlayStyleBook.parse(b.toConf());
      expect(back.warnings, isEmpty);
      expect(back.rotation, b.rotation);
      for (final id in b.styles.keys) {
        expect(back.styles[id], b.styles[id]);
      }
    });

    test('styles survive a JSON round trip', () {
      final s = PlayStyleBook.builtIn.styles['maniac']!.copyWith(
        values: {'risk.risk_tolerance': 0.1},
      );
      expect(PlayStyle.fromJson(s.toJson()), s);
    });

    test('seats take styles in rotation, starting at seat 1', () {
      final b = PlayStyleBook.builtIn;
      expect(b.forSeat(1).id, 'shark');
      expect(b.forSeat(2).id, 'rock');
      expect(b.forSeat(8).id, 'shark');
      expect(b.forSeat(0).id, 'gambler');
      final custom = SeatStyles(b, {2: PlayStyle.neutral});
      expect(custom.forSeat(2), PlayStyle.neutral);
      expect(custom.forSeat(3).id, 'calculator');
    });
  });

  group('poker decisions', () {
    PokerSpot spot({
      double equity = 0.5,
      int board = 3,
      int toCall = 0,
      int pot = 200,
      int chips = 1000,
      int opponents = 1,
    }) => PokerSpot(
      equity: equity,
      boardCards: board,
      toCall: toCall,
      pot: pot,
      chips: chips,
      bigBlind: 20,
      opponents: opponents,
    );

    /// How often [style] takes [action] in [s], over many tries.
    double rate(
      PlayStyle style,
      PokerSpot s,
      PokerAction action, {
      BotLevel level = BotLevel.hard,
      int n = 2000,
    }) {
      final brain = PokerBrain(level, Random(5));
      var hits = 0;
      for (var i = 0; i < n; i++) {
        if (brain.decide(s, style).action == action) hits++;
      }
      return hits / n;
    }

    PlayStyle styleWith(Map<String, double> v) =>
        PlayStyle.neutral.copyWith(values: v);

    test('nobody folds when checking is free', () {
      final rng = Random(3);
      for (final style in [
        ...PlayStyleBook.builtIn.styles.values,
        styleWith({for (final a in playStyleAttributes) a.key: 0}),
        styleWith({for (final a in playStyleAttributes) a.key: 1}),
      ]) {
        for (final level in BotLevel.values) {
          final brain = PokerBrain(level, rng);
          for (var i = 0; i < 300; i++) {
            final d = brain.decide(
              spot(
                equity: rng.nextDouble(),
                board: [0, 3, 4, 5][rng.nextInt(4)],
                opponents: 1 + rng.nextInt(5),
              ),
              style,
            );
            expect(d.action, isNot(PokerAction.fold));
          }
        }
      }
    });

    test('aggressive players bet strong hands more than passive ones', () {
      final s = spot(equity: 0.8);
      final hot = rate(
        styleWith({'betting.aggression': 1}),
        s,
        PokerAction.raise,
      );
      final cold = rate(
        styleWith({'betting.aggression': 0}),
        s,
        PokerAction.raise,
      );
      expect(hot, greaterThan(cold + 0.3));
    });

    test('bluffers bet weak hands more, and never bluff five-way', () {
      final s = spot(equity: 0.1);
      final big = rate(styleWith({'bluffing.bluff': 1}), s, PokerAction.raise);
      final none = rate(styleWith({'bluffing.bluff': 0}), s, PokerAction.raise);
      expect(big, greaterThan(0.3));
      expect(none, 0);
      final multi = rate(
        styleWith({'bluffing.bluff': 1}),
        spot(equity: 0.02, opponents: 4),
        PokerAction.raise,
      );
      expect(multi, lessThan(0.15));
    });

    test('bluff catchers call middling hands on the river more', () {
      // Pot odds 0.25; equity just under what a neutral player wants.
      final s = spot(equity: 0.24, board: 5, toCall: 100, pot: 300);
      final catcher = rate(
        styleWith({'defense.bluff_catching': 1}),
        s,
        PokerAction.call,
      );
      final folder = rate(
        styleWith({'defense.bluff_catching': 0}),
        s,
        PokerAction.call,
      );
      expect(catcher, greaterThan(0.9));
      expect(folder, lessThan(0.1));
    });

    test('even keen bluff catchers fold when the price is far too high', () {
      final s = spot(equity: 0.1, board: 5, toCall: 400, pot: 400);
      final style = PlayStyleBook.builtIn.styles['fish']!.copyWith(
        values: {'defense.bluff_catching': 1},
      );
      expect(rate(style, s, PokerAction.call), 0);
    });

    test('slow players check monsters on the flop, never on the river', () {
      final trapper = styleWith({
        'betting.slow_play': 1,
        'betting.aggression': 1,
      });
      final flop = rate(trapper, spot(equity: 0.95), PokerAction.call);
      final river = rate(
        trapper,
        spot(equity: 0.95, board: 5),
        PokerAction.call,
      );
      expect(flop, greaterThan(0.4));
      expect(river, 0);
      final multi = rate(
        trapper,
        spot(equity: 0.95, opponents: 3),
        PokerAction.call,
      );
      expect(multi, lessThan(0.1));
    });

    test('careful players need more to risk their stack', () {
      // Calling 600 of 1000 chips into a 900 pot: pot odds 0.4.
      final s = spot(equity: 0.47, toCall: 600, pot: 900);
      final brave = rate(
        styleWith({'risk.risk_tolerance': 1}),
        s,
        PokerAction.call,
      );
      final careful = rate(
        styleWith({'risk.risk_tolerance': 0}),
        s,
        PokerAction.call,
      );
      expect(brave, greaterThan(careful + 0.5));
    });

    test('bigger bet size means bigger bets', () {
      int average(PlayStyle style) {
        final brain = PokerBrain(BotLevel.hard, Random(2));
        var total = 0, count = 0;
        for (var i = 0; i < 500; i++) {
          final d = brain.decide(spot(equity: 0.8, chips: 5000), style);
          if (d.action == PokerAction.raise) {
            total += d.raiseBy;
            count++;
          }
        }
        return total ~/ count;
      }

      final big = average(
        styleWith({'betting.bet_size': 1, 'betting.aggression': 1}),
      );
      final small = average(
        styleWith({'betting.bet_size': 0, 'betting.aggression': 1}),
      );
      expect(big, greaterThan(small * 2));
    });

    test('bluffs never shove a deep stack', () {
      final brain = PokerBrain(BotLevel.hard, Random(8));
      final style = styleWith({'bluffing.bluff': 1, 'risk.risk_tolerance': 0});
      for (var i = 0; i < 500; i++) {
        final d = brain.decide(spot(equity: 0.05, chips: 3000), style);
        expect(d.allIn, isFalse);
      }
    });
  });

  group("Hold'em with play styles", () {
    test('a table of every built-in style plays to the end', () {
      final names = [for (var i = 0; i < 7; i++) 'P$i'];
      final def = gameRegistry['texas-holdem']!;
      expect(def.usesPlayStyles, isTrue);
      for (var seed = 0; seed < 2; seed++) {
        final rng = Random(seed);
        final game = def.create(names, rng);
        final styles = SeatStyles(PlayStyleBook.builtIn);
        playOut(
          game,
          (s) => def.botFor(BotLevel.normal, s, styles: styles),
          rng,
        );
        expect(game.isOver, isTrue);
      }
    });

    test('a loose table sees more flops than a tight one', () {
      double flopRate(PlayStyle style) {
        final rng = Random(4);
        final game = TexasHoldem(['A', 'B', 'C', 'D'], random: rng);
        final bot = TexasHoldemBot(BotLevel.normal, style);
        var hands = 0, flops = 0;
        var sawFlop = false;
        for (var i = 0; i < 4000 && !game.isOver && hands < 60; i++) {
          if (game.table.board.length >= 3) sawFlop = true;
          final s = game.awaiting.first;
          final before = game.handsPlayed;
          game.play(s, bot.choose(game.view(s), rng));
          if (game.handsPlayed > before) {
            hands++;
            if (sawFlop) flops++;
            sawFlop = false;
          }
        }
        return flops / hands;
      }

      final loose = flopRate(
        PlayStyle.neutral.copyWith(
          values: {'hands.tightness': 0, 'defense.bluff_catching': 1},
        ),
      );
      final tight = flopRate(
        PlayStyle.neutral.copyWith(
          values: {'hands.tightness': 1, 'defense.bluff_catching': 0},
        ),
      );
      expect(loose, greaterThan(tight));
    });

    test('other games ignore play styles', () {
      final def = gameRegistry['hearts']!;
      expect(def.usesPlayStyles, isFalse);
      expect(
        def.botFor(
          BotLevel.normal,
          1,
          styles: SeatStyles(PlayStyleBook.builtIn),
        ),
        isA<HeartsBot>(),
      );
    });
  });
}
