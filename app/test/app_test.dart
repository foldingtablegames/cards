import 'package:cardhouse/main.dart';
import 'package:cardhouse/session/local_session.dart';
import 'package:cardhouse/ui/suit_picker.dart';
import 'package:cardhouse/ui/table_screen.dart';
import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('home lists every game', (tester) async {
    tester.view.physicalSize = const Size(1600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FoldingTableApp());
    for (final g in gameCatalog.where((g) => g.listed)) {
      expect(find.text(g.name), findsOneWidget);
    }
  });

  testWidgets('Solitaire tile opens the variant picker', (tester) async {
    tester.view.physicalSize = const Size(1600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FoldingTableApp());
    await tester.tap(find.text('Solitaire'));
    await tester.pumpAndSettle();
    for (final g in solitaireVariants) {
      expect(find.text(g.name), findsOneWidget);
    }
    await tester.tap(find.text('FreeCell'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('sol-c0')), findsOneWidget);
    expect(find.byKey(const ValueKey('sol-f3')), findsOneWidget);
    expect(find.textContaining('Moves 0'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Give up asks before ending a solitaire deal', (tester) async {
    tester.view.physicalSize = const Size(1600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FoldingTableApp());
    await tester.tap(find.text('Solitaire'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('FreeCell'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byTooltip('Give up'));
    await tester.pumpAndSettle();
    expect(find.text('Give up this game?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('resign-cancel')));
    await tester.pumpAndSettle();
    expect(find.text('Give up this game?'), findsNothing);
    expect(find.textContaining('Moves 0'), findsOneWidget);
    expect(find.text('Game over.'), findsNothing);

    await tester.tap(find.byTooltip('Give up'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('resign-confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Give up this game?'), findsNothing);
    expect(find.byTooltip('Give up'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byIcon(Icons.flag_outlined),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  for (final def in gameRegistry.values) {
    testWidgets('${def.info.name}: play a few turns at the table', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final session = LocalSession(
        def,
        players: def.info.defaultPlayers,
        level: BotLevel.normal,
        playerName: 'Me',
        botDelay: const Duration(milliseconds: 10),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TableScreen(session: session, title: def.info.name),
        ),
      );
      for (var i = 0; i < 40 && !session.view!.over; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        final v = session.view!;
        if (v.moves.isEmpty) continue;
        final m = v.moves.first;
        if (m.card != null && m.pile == null) {
          // Tap the card in hand; pick from the sheet if several moves.
          final idx = v.hand.indexWhere((c) => c.code == m.card);
          await tester.tap(
            find.byType(GestureDetector).at(0),
            warnIfMissed: false,
          );
          expect(idx, greaterThanOrEqualTo(0));
          session.play(m.id);
        } else if (m.card == null && m.pile == null && m.picksSuit) {
          // Suit choices share one button that opens the suit picker.
          await tester.tap(find.text('${m.choice}…').first);
          await tester.pumpAndSettle();
          final symbol = m.suit == 'N'
              ? 'NT'
              : SuitInfo.fromLetter(m.suit!).symbol;
          await tester.tap(
            find.descendant(
              of: find.byType(SuitPicker),
              matching: find.text(symbol),
            ),
          );
          await tester.pumpAndSettle();
        } else if (m.card == null && m.pile == null) {
          await tester.tap(find.text(m.label).first);
        } else {
          session.play(m.id);
        }
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
