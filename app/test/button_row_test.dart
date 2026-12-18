import 'package:cardhouse/session/local_session.dart';
import 'package:cardhouse/ui/table_screen.dart';
import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// A Spades bid offers 14 buttons (Nil to 13), more than fit on a phone.
/// The row scrolls sideways, and every way of scrolling reaches the last
/// one: touch, mouse drag and a mouse wheel.
void main() {
  Future<void> openBidding(WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = LocalSession(
      gameRegistry['spades']!,
      players: 4,
      level: BotLevel.normal,
      playerName: 'Me',
      botDelay: const Duration(milliseconds: 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: TableScreen(session: session, title: 'Spades'),
      ),
    );
    for (var i = 0; i < 50 && find.text('13').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 5));
    }
    expect(find.widgetWithText(FilledButton, '13'), findsOneWidget);
  }

  bool onScreen(WidgetTester tester, String label) {
    final r = tester.getRect(find.widgetWithText(FilledButton, label));
    return r.left >= 0 && r.right <= 430;
  }

  final row = find.byKey(const ValueKey('buttons'));

  testWidgets('the last bid is off screen until the row scrolls', (
    tester,
  ) async {
    await openBidding(tester);
    expect(onScreen(tester, 'Nil'), isTrue);
    expect(onScreen(tester, '13'), isFalse);
    await tester.drag(row, const Offset(-2000, 0));
    await tester.pumpAndSettle();
    expect(onScreen(tester, '13'), isTrue);
  });

  testWidgets('a mouse can drag the row', (tester) async {
    await openBidding(tester);
    await tester.drag(
      row,
      const Offset(-2000, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(onScreen(tester, '13'), isTrue);
  });

  testWidgets('a mouse wheel scrolls the row sideways', (tester) async {
    await openBidding(tester);
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(tester.getCenter(row)));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 2000)));
    await tester.pumpAndSettle();
    expect(onScreen(tester, '13'), isTrue);
  });

  testWidgets('a bar under the row shows there are more buttons', (
    tester,
  ) async {
    await openBidding(tester);
    // The bar fades in over a few frames.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    final paint = tester.widget<CustomPaint>(
      find
          .descendant(
            of: find.descendant(of: row, matching: find.byType(RawScrollbar)),
            matching: find.byType(CustomPaint),
          )
          .first,
    );
    final bar = paint.foregroundPainter! as ScrollbarPainter;
    expect(bar.fadeoutOpacityAnimation.value, 1);
  });
}
