import 'dart:math';

import 'package:cardhouse/session/local_session.dart';
import 'package:cardhouse/theme/game_theme.dart';
import 'package:cardhouse/ui/brand.dart';
import 'package:cardhouse/ui/table_screen.dart';
import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// The brand fonts, so text is measured as players see it (the test font
/// draws every glyph as a square and hides clipping).
Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(rootBundle.load('assets/fonts/$f'));
    }
    await loader.load();
  }

  await family('Inter', [
    'inter-latin-400-normal.ttf',
    'inter-latin-500-normal.ttf',
    'inter-latin-600-normal.ttf',
  ]);
  await family('Inter Tight', [
    'inter-tight-latin-400-normal.ttf',
    'inter-tight-latin-600-normal.ttf',
  ]);
  await family('Card Suits', ['card-suits.ttf']);
}

/// Text squeezed into a box shorter than its lines: the top or bottom of
/// the letters is cut off (bid buttons were, on phones).
List<String> _squashed(WidgetTester tester) {
  final out = <String>[];
  void visit(RenderObject o) {
    if (o is RenderParagraph && o.hasSize && !o.didExceedMaxLines) {
      final text = o.text.toPlainText();
      final need = o.getMaxIntrinsicHeight(o.size.width);
      if (text.trim().isNotEmpty && o.size.height + 0.5 < need) {
        out.add('"$text" is ${o.size.height} tall, needs $need');
      }
    }
    o.visitChildren(visit);
  }

  for (final v in tester.binding.renderViews) {
    visit(v);
  }
  return out;
}

/// Every label on the table fits its box, on a phone held either way and
/// with the system text size raised, and nothing overflows the screen.
void main() {
  const screens = {'portrait': Size(390, 844), 'landscape': Size(844, 390)};
  for (final def in gameRegistry.values) {
    for (final e in screens.entries) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('${def.info.name} (${e.key}, text x$scale): text fits', (
          tester,
        ) async {
          await tester.runAsync(_loadFonts);
          tester.view.physicalSize = e.value;
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          final solo = def.info.family == 'solitaire';
          final session = LocalSession(
            def,
            players: solo ? 1 : def.info.maxPlayers.clamp(2, 4),
            level: BotLevel.normal,
            playerName: 'Me',
            botDelay: const Duration(milliseconds: 1),
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: brandTheme(),
              builder: (_, child) =>
                  GameTheme(data: GameThemes.fallback, child: child!),
              home: TableScreen(session: session, title: def.info.name),
            ),
          );
          await tester.pump();
          final rng = Random(5);
          for (var i = 0; i < 60 && !session.view!.over; i++) {
            await tester.pump(const Duration(milliseconds: 5));
            final v = session.view!;
            expect(_squashed(tester), isEmpty, reason: 'step $i: ${v.status}');
            expect(tester.takeException(), isNull);
            if (v.moves.isNotEmpty) {
              session.play(def.bot(BotLevel.normal, 0).choose(v, rng));
              await tester.pump();
            }
          }
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        });
      }
    }
  }
}
