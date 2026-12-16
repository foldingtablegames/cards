import 'package:cardhouse/main.dart';
import 'package:cardhouse/ui/brand.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

/// The lobby's app bar must fit from small phones up: the mark, the name
/// and the buttons may never overlap, and nothing may overflow.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final width in [320.0, 360.0, 390.0, 430.0, 639.0, 640.0, 800.0]) {
    testWidgets('app bar fits at ${width.toInt()} px', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const FoldingTableApp());
      await tester.pump();

      final bar = find.byType(AppBar);
      final mark = tester.getRect(find.byType(FoldingTableMark).first);
      final title = find.descendant(
        of: bar,
        matching: find.text('Folding Table'),
      );
      final titleRect = title.evaluate().isEmpty
          ? mark
          : mark.expandToInclude(tester.getRect(title));
      final buttons = find.descendant(
        of: bar,
        matching: find.byWidgetPredicate(
          (w) => w is IconButton || w is ActionChip,
        ),
      );
      expect(buttons, findsWidgets);
      for (final e in buttons.evaluate()) {
        final r = tester.getRect(find.byWidget(e.widget));
        expect(
          r.left >= titleRect.right,
          isTrue,
          reason: '${e.widget.runtimeType} at $r overlaps the title $titleRect',
        );
        expect(r.right <= width, isTrue);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
