import 'dart:math';

import 'package:cardhouse/session/local_session.dart';
import 'package:cardhouse/ui/brand.dart';
import 'package:cardhouse/ui/table_screen.dart';
import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// With the app's own theme, every label in the table's action row (Pass,
/// Knock, bids) must fit its button: none cut off at the bottom.
void main() {
  var checked = 0;
  for (final def in gameRegistry.values) {
    if (def.info.family == 'solitaire') continue;
    testWidgets('${def.info.name}: action button labels fit', (tester) async {
      tester.view.physicalSize = const Size(400, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final session = LocalSession(
        def,
        players: def.info.maxPlayers.clamp(2, 6),
        level: BotLevel.normal,
        playerName: 'Me',
        botDelay: const Duration(milliseconds: 1),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: brandTheme(),
          home: TableScreen(session: session, title: def.info.name),
        ),
      );
      await tester.pump();

      void checkButtons(int step) {
        final labels = find.descendant(
          of: find.byKey(const ValueKey('buttons')),
          matching: find.byType(Text),
        );
        for (final e in labels.evaluate()) {
          final p = e.renderObject! as RenderParagraph;
          final need = p.getMaxIntrinsicHeight(p.size.width);
          expect(
            p.size.height,
            greaterThanOrEqualTo(need - 0.5),
            reason:
                '"${p.text.toPlainText()}" is ${p.size.height}px tall '
                'but needs ${need}px (step $step)',
          );
          checked++;
        }
      }

      final rng = Random(3);
      for (var i = 0; i < 150 && !session.view!.over; i++) {
        await tester.pump(const Duration(milliseconds: 5));
        checkButtons(i);
        final v = session.view!;
        if (v.moves.isNotEmpty) {
          session.play(def.bot(BotLevel.normal, 0).choose(v, rng));
          await tester.pump();
        }
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  test('some action buttons were checked', () {
    expect(checked, greaterThan(0));
  });
}
