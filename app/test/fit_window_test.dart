import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/session/local_session.dart';
import 'package:ftg/ui/table_screen.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// The whole table fits the window: your hand, the status and the action
/// buttons are on screen without scrolling, on phones held either way and
/// on laptop and desktop browser windows (sizes are the page's viewport,
/// inside the browser's own bars).
void main() {
  const screens = {
    'small phone, browser bars showing': (Size(375, 548), 4),
    'Android phone': (Size(360, 640), 6),
    'iPhone': (Size(390, 664), 6),
    'phone on its side': (Size(844, 340), 6),
    'tablet': (Size(1024, 700), 6),
    'laptop': (Size(1366, 657), 6),
    'desktop': (Size(1920, 969), 6),
  };
  for (final def in gameRegistry.values) {
    if (def.info.family == 'solitaire') continue;
    for (final e in screens.entries) {
      final (size, most) = e.value;
      final players = def.info.maxPlayers.clamp(2, most);
      testWidgets('${def.info.name} ($players players, ${e.key}): fits', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final session = LocalSession(
          def,
          players: players,
          level: BotLevel.normal,
          playerName: 'Me',
          botDelay: const Duration(milliseconds: 1),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: TableScreen(session: session, title: def.info.name),
          ),
        );
        await tester.pump();
        final screen = Offset.zero & size;
        void check(int step) {
          for (final key in ['status', 'buttons', 'hand']) {
            final f = find.byKey(ValueKey(key));
            if (f.evaluate().isEmpty) continue;
            final r = tester.getRect(f);
            expect(
              r.bottom <= screen.bottom + 0.5 && r.top >= 0,
              isTrue,
              reason: '$key is at $r on a $size window (step $step)',
            );
          }
        }

        check(0);
        // Hands grow and piles fill as the game goes on (Blackjack): the
        // table still fits.
        final rng = Random(7);
        for (var i = 1; i <= 60 && !session.view!.over; i++) {
          await tester.pump(const Duration(milliseconds: 5));
          final v = session.view!;
          if (v.moves.isNotEmpty) {
            session.play(def.bot(BotLevel.normal, 0).choose(v, rng));
            await tester.pump();
          }
          check(i);
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}
