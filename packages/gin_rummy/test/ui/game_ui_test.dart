import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gin_rummy/ai/computer_player.dart';
import 'package:gin_rummy/engine/engine.dart';
import 'package:gin_rummy/ui/game_controller.dart';
import 'package:gin_rummy/ui/game_screen.dart';
import 'package:gin_rummy/ui/new_game_screen.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 20; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// Plays the human side through the UI until the hand ends.
Future<void> _playHandThroughUi(WidgetTester t, GameController c) async {
  for (var step = 0; step < 400 && !c.hand.isFinished; step++) {
    await _settle(t);
    if (c.hand.isFinished) break;
    if (!c.isHumanTurn) continue;
    switch (c.hand.phase) {
      case HandPhase.upcardOffer:
        await t.tap(find.byKey(const Key('passUpcard')));
      case HandPhase.draw:
        await t.tap(find.byKey(const Key('stock')));
      case HandPhase.discard:
        // Select the card that leaves the least deadwood.
        final options = c.hand.legalDiscards()
          ..sort(
            (a, b) =>
                c.hand.deadwoodAfterDiscard(a) - c.hand.deadwoodAfterDiscard(b),
          );
        final card = options.first;
        await t.tap(find.byKey(ValueKey('hand-${card.code}')));
        await t.pump();
        final knock = find.byKey(const Key('knock'));
        await t.tap(
          knock.evaluate().isNotEmpty
              ? knock
              : find.byKey(const Key('discard')),
        );
      case HandPhase.finished:
        break;
    }
  }
  await _settle(t);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('new game screen shows options and starts a game', (t) async {
    t.view.physicalSize = const Size(1200, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: NewGameScreen()));
    await t.pumpAndSettle();
    expect(find.text('Oklahoma Gin'), findsOneWidget);
    expect(find.text('Straight Gin'), findsOneWidget);
    await t.tap(find.text('Hard'));
    await t.pump();
    await t.tap(find.byKey(const Key('startGame')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('scoreline')), findsOneWidget);
    expect(find.byKey(const Key('stock')), findsOneWidget);
    await _settle(t); // let the computer finish its move
  });

  for (final seed in [1, 2, 3]) {
    testWidgets('plays a full hand through the UI (seed $seed)', (t) async {
      t.view.physicalSize = const Size(1200, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final c = GameController(
        rules: GameRules.standard,
        difficulty: Difficulty.easy,
        random: Random(seed),
        computerDelay: Duration.zero,
      );
      await t.pumpWidget(
        MaterialApp(
          home: GameScreen(
            rules: GameRules.standard,
            difficulty: Difficulty.easy,
            controller: c,
          ),
        ),
      );
      await _playHandThroughUi(t, c);
      expect(c.hand.isFinished, isTrue);
      expect(find.byKey(const Key('resultText')), findsOneWidget);
      expect(c.match.history.length, 1);
      if (!c.match.isOver) {
        await t.tap(find.byKey(const Key('nextHand')));
        await _settle(t);
        expect(c.hand.isFinished, isFalse);
        expect(find.byKey(const Key('resultText')), findsNothing);
      }
    });
  }

  testWidgets('giving up asks first, then ends the match', (t) async {
    t.view.physicalSize = const Size(1200, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    // Gin only, so the computer cannot end the hand by knocking before
    // the human has acted and the flag is always there.
    final rules = GameRules.standard.copyWith(knockLimit: 0);
    final c = GameController(
      rules: rules,
      difficulty: Difficulty.easy,
      random: Random(9),
      computerDelay: Duration.zero,
    );
    await t.pumpWidget(
      MaterialApp(
        home: GameScreen(rules: rules, difficulty: Difficulty.easy, controller: c),
      ),
    );
    await _settle(t);

    // Cancelling keeps the match going.
    await t.tap(find.byKey(const Key('giveUp')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('resign-cancel')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gaveUpText')), findsNothing);
    expect(c.resigned, isFalse);

    // Confirming covers the table and the computer stops playing.
    await t.tap(find.byKey(const Key('giveUp')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('resign-confirm')));
    await t.pumpAndSettle();
    expect(c.resigned, isTrue);
    expect(find.byKey(const Key('gaveUpText')), findsOneWidget);
  });

  testWidgets('narrow phone layout has no overflow', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = GameController(
      rules: GameRules.standard,
      difficulty: Difficulty.hard,
      random: Random(5),
      computerDelay: Duration.zero,
    );
    await t.pumpWidget(
      MaterialApp(
        home: GameScreen(
          rules: GameRules.standard,
          difficulty: Difficulty.hard,
          controller: c,
        ),
      ),
    );
    await _playHandThroughUi(t, c);
    expect(t.takeException(), isNull);
  });
}
