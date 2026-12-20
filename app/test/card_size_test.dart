import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/session/local_session.dart';
import 'package:ftg/ui/table_screen.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:ftg_ui/ftg_ui.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// Cards are large enough to read: your hand takes about a fifth of a
/// phone's width, and the stock and discard grow into the empty middle of
/// the table instead of staying hand-sized (issue: cards too small).
void main() {
  Future<(double, double)> sizes(
    WidgetTester tester,
    String game,
    Size size,
    int players,
  ) async {
    final def = gameRegistry.values.firstWhere((d) => d.info.name == game);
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
        home: TableScreen(session: session, title: game),
      ),
    );
    await tester.pump();
    final hand = tester.getSize(
      find
          .descendant(
            of: find.byKey(const ValueKey('hand')),
            matching: find.byType(PlayingCardView),
          )
          .first,
    );
    final discard = tester.getSize(
      find
          .descendant(
            of: find.byKey(const ValueKey('pile-discard')),
            matching: find.byType(PlayingCardView),
          )
          .first,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    return (hand.width, discard.width);
  }

  testWidgets('Crazy Eights on a phone: large hand and middle cards', (
    tester,
  ) async {
    final (hand, discard) = await sizes(
      tester,
      'Crazy Eights',
      const Size(374, 760),
      4,
    );
    expect(hand, greaterThanOrEqualTo(70));
    expect(discard, greaterThan(hand));
  });

  testWidgets('Crazy Eights on a desktop: cards larger than before', (
    tester,
  ) async {
    final (hand, discard) = await sizes(
      tester,
      'Crazy Eights',
      const Size(1920, 969),
      4,
    );
    expect(hand, greaterThan(100));
    expect(discard, greaterThan(hand));
  });
}
