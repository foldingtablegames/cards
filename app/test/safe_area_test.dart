import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/session/local_session.dart';
import 'package:ftg/ui/table_screen.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// Phones draw the app under the status bar, the gesture or button bar and,
/// on their side, the camera cutout (Android 15 makes this the rule). The
/// table's seats, hand and buttons must stay clear of all of them.
///
/// On a phone on its side the table is taller than the screen and scrolls
/// (issue #72), so there only the sides are checked: nothing may sit under
/// the camera cutout. Phones are kept upright for now (PhoneOrientation),
/// but the check stays for when landscape comes back.
void main() {
  const phones = {
    // Status bar on top, three-button navigation bar at the bottom.
    'phone, portrait': (
      size: Size(412, 915),
      padding: FakeViewPadding(top: 24, bottom: 48),
      vertical: true,
    ),
    // On its side: camera cutout on the left, gesture bar at the bottom.
    'phone, landscape': (
      size: Size(915, 412),
      padding: FakeViewPadding(left: 32, top: 24, bottom: 24),
      vertical: false,
    ),
  };
  for (final def in gameRegistry.values) {
    for (final e in phones.entries) {
      testWidgets('${def.info.name} (${e.key}): clear of system bars', (
        tester,
      ) async {
        final size = e.value.size;
        final inset = e.value.padding;
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = inset;
        tester.view.viewPadding = inset;
        addTearDown(tester.view.reset);
        final solo = def.info.family == 'solitaire';
        final players = solo ? 1 : def.info.maxPlayers.clamp(2, 4);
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

        final safe = Rect.fromLTRB(
          inset.left,
          inset.top,
          size.width - inset.right,
          size.height - inset.bottom,
        );
        final keys = [
          if (solo)
            for (final p in session.view!.piles) ValueKey('sol-${p.id}'),
          for (var s = 1; s < players; s++) ValueKey('seat$s'),
          if (!solo) const ValueKey('status'),
          if (!solo) const ValueKey('hand'),
          const ValueKey('buttons'),
          if (!solo && session.view!.seatPileCards > 0)
            const ValueKey('ownPiles'),
        ];
        var checked = 0;
        for (final k in keys) {
          final found = find.byKey(k);
          if (found.evaluate().isEmpty) continue;
          final r = tester.getRect(found);
          checked++;
          if (e.value.vertical) {
            expect(r.top, greaterThanOrEqualTo(safe.top - 0.5), reason: '$k');
            expect(
              r.bottom,
              lessThanOrEqualTo(safe.bottom + 0.5),
              reason: '$k',
            );
          }
          // A row wider than the screen scrolls sideways, so only rows that
          // fit are checked against the sides.
          if (r.width <= safe.width) {
            expect(r.left, greaterThanOrEqualTo(safe.left - 0.5), reason: '$k');
            expect(r.right, lessThanOrEqualTo(safe.right + 0.5), reason: '$k');
          }
        }
        expect(checked, greaterThan(0));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}
