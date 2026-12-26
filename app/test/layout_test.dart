import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/session/local_session.dart';
import 'package:ftg/ui/table_screen.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// Seats, the status line, the button row and the hand must not move or
/// change size while a game is played. Only rotating or resizing may.
void main() {
  const screens = {
    'landscape': Size(1280, 800),
    'portrait': Size(400, 860),
    // A small phone: six players wrap the seats onto two rows.
    'small phone': Size(375, 667),
    // Short windows get the compact table.
    'small Android phone': Size(360, 640),
    'phone on its side': Size(844, 340),
    'laptop': Size(1366, 657),
  };
  // A side's melds can outgrow the eight slots Canasta reserves; the extra
  // pile must scroll in the middle, not shrink the hand and move the status
  // line (this deal makes a tenth meld at step 37).
  testWidgets('Canasta: an extra meld pile moves nothing', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final def = gameRegistry['canasta']!;
    final session = LocalSession(
      def,
      players: 4,
      level: BotLevel.normal,
      playerName: 'Me',
      botDelay: const Duration(milliseconds: 1),
      random: Random(15),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: TableScreen(session: session, title: def.info.name),
      ),
    );
    await tester.pump();
    Rect status() => tester.getRect(find.byKey(const ValueKey('status')));
    final first = status();
    final piles = session.view!.piles.length;
    final rng = Random(3);
    for (var i = 0; i < 60 && !session.view!.over; i++) {
      await tester.pump(const Duration(milliseconds: 5));
      final v = session.view!;
      if (v.moves.isNotEmpty) {
        session.play(def.bot(BotLevel.normal, 0).choose(v, rng));
        await tester.pump();
      }
      expect(status(), first, reason: 'status moved at step $i');
    }
    expect(session.view!.piles.length, greaterThan(piles));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  for (final def in gameRegistry.values) {
    for (final e in screens.entries) {
      testWidgets('${def.info.name} (${e.key}): layout stays put', (
        tester,
      ) async {
        tester.view.physicalSize = e.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final solo = def.info.family == 'solitaire';
        final players = solo ? 1 : def.info.maxPlayers.clamp(2, 6);
        final session = LocalSession(
          def,
          players: players,
          level: BotLevel.normal,
          playerName: 'Me',
          botDelay: const Duration(milliseconds: 1),
          // A fixed deal, so a failure can be replayed.
          random: Random(11),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: TableScreen(session: session, title: def.info.name),
          ),
        );
        await tester.pump();

        final keys = [
          if (solo)
            for (final p in session.view!.piles)
              if (p.id != 'waste' && p.id != 'done') ValueKey('sol-${p.id}'),
          for (var s = 1; s < players; s++) ValueKey('seat$s'),
          if (!solo) const ValueKey('status'),
          const ValueKey('buttons'),
          if (session.view!.extra['pegBoard'] != null)
            const ValueKey('pegBoard'),
          if (!solo && session.view!.seatPileCards > 0)
            const ValueKey('ownPiles'),
        ];
        Map<Key, Rect> rects() => {
          for (final k in keys)
            if (find.byKey(k).evaluate().isNotEmpty)
              k: tester.getRect(find.byKey(k)),
        };
        final first = rects();
        expect(first.length, keys.length);

        final rng = Random(3);
        for (var i = 0; i < 150 && !session.view!.over; i++) {
          await tester.pump(const Duration(milliseconds: 5));
          final v = session.view!;
          if (v.moves.isNotEmpty) {
            session.play(def.bot(BotLevel.normal, 0).choose(v, rng));
            await tester.pump();
          }
          final now = rects();
          for (final k in keys) {
            expect(
              now[k],
              first[k],
              reason: '$k moved at step $i (${v.status})',
            );
          }
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}
