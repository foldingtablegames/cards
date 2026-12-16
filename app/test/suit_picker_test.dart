import 'package:cardhouse/theme/game_theme.dart';
import 'package:cardhouse/ui/suit_picker.dart';
import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Card;

List<MoveOption> _moves(List<String> suits) => [
  for (final s in suits)
    MoveOption(
      'call:$s',
      'Call $s',
      suit: s,
      choice: 'Name trump',
      hint: 'Pick trump for this hand.',
    ),
];

class _Probe {
  String? result;
  bool done = false;
}

/// Opens the picker for [moves] and returns what it will report.
Future<_Probe> _open(WidgetTester tester, List<MoveOption> moves) async {
  final probe = _Probe();
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () async {
              probe.result = await showSuitPicker(context, moves);
              probe.done = true;
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return probe;
}

void main() {
  for (final table in GameThemes.tables) {
    for (final size in const [
      Size(400, 860),
      Size(1280, 800),
      Size(800, 360),
    ]) {
      testWidgets('${table.name} at $size: diamond of four suits, hint below', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: GameTheme(
              data: GameThemes.fallback.copyWithTable(table),
              child: Builder(
                builder: (context) => TextButton(
                  onPressed: () =>
                      showSuitPicker(context, _moves(['C', 'H', 'S'])),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Name trump'), findsOneWidget);

        Offset c(String sym) => tester.getCenter(find.text(sym));
        final s = c('♠'), h = c('♥'), cl = c('♣'), d = c('♦');
        // Spades top, hearts right, clubs bottom, diamonds left.
        expect(s.dy, lessThan(h.dy));
        expect(cl.dy, greaterThan(h.dy));
        expect(h.dx, greaterThan(s.dx));
        expect(d.dx, lessThan(s.dx));
        expect((s.dx - cl.dx).abs(), lessThan(1));
        expect((h.dy - d.dy).abs(), lessThan(1));
        // Instructions sit under the diamond.
        final hint = tester.getRect(
          find.byKey(const ValueKey('suitPickerHint')),
        );
        expect(hint.top, greaterThan(cl.dy));
      });
    }
  }

  testWidgets('tapping a suit returns its move; greyed suits do nothing', (
    tester,
  ) async {
    final p = await _open(tester, _moves(['C', 'H', 'S']));
    await tester.tap(find.text('♦'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(p.done, isFalse);
    await tester.tap(find.text('♥'));
    await tester.pumpAndSettle();
    expect(p.result, 'call:H');
  });

  testWidgets('a letter key picks that suit', (tester) async {
    final p = await _open(tester, _moves(['C', 'D', 'H', 'S']));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.pumpAndSettle();
    expect(p.result, 'call:S');
  });

  testWidgets('Back cancels', (tester) async {
    final p = await _open(tester, _moves(['C', 'D', 'H', 'S']));
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(p.done, isTrue);
    expect(p.result, isNull);
  });

  testWidgets('no trump sits in the middle', (tester) async {
    final p = await _open(tester, [
      for (final s in ['C', 'D', 'H', 'S', 'N'])
        MoveOption('bid:2$s', '2$s', suit: s, choice: 'Bid 2'),
    ]);
    final nt = tester.getCenter(find.text('NT'));
    expect((nt.dx - tester.getCenter(find.text('♠')).dx).abs(), lessThan(1));
    expect(nt.dy, greaterThan(tester.getCenter(find.text('♠')).dy));
    expect(nt.dy, lessThan(tester.getCenter(find.text('♣')).dy));
    await tester.tap(find.text('NT'));
    await tester.pumpAndSettle();
    expect(p.result, 'bid:2N');
  });
}
