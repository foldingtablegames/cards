import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/ui/form_dialog.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// A form with enough text to need more room than a phone has left above
/// its keyboard.
Widget _form() => FormDialog(
  title: const Text('Add a recovery email'),
  content: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 4; i++)
        const Text(
          'Optional. If you lose every passkey and device, we can email '
          'you a sign-in link. We keep only a scrambled form of the address.',
        ),
      const TextField(
        key: ValueKey('field'),
        autofocus: true,
        decoration: InputDecoration(labelText: 'Email'),
      ),
    ],
  ),
  actions: [TextButton(onPressed: () {}, child: const Text('Save'))],
);

/// The dialog's visible panel (the AlertDialog widget itself spans the
/// whole screen, padding included).
final _panel = find
    .descendant(of: find.byType(AlertDialog), matching: find.byType(Material))
    .first;

/// Opens the form the way the app does, with showDialog.
Future<void> _open(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () =>
                showDialog<void>(context: context, builder: (_) => _form()),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
}

void main() {
  for (final (w, h) in [(360.0, 640.0), (390.0, 844.0), (640.0, 360.0)]) {
    testWidgets(
      'a form stays readable above the keyboard at ${w.toInt()}x${h.toInt()} (#90)',
      (tester) async {
        tester.view.physicalSize = Size(w, h);
        tester.view.devicePixelRatio = 1;
        // A typical phone keyboard: about 40% of the screen, at least 200 px.
        final keyboard = (h * 0.4).clamp(200.0, 340.0);
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        addTearDown(tester.view.reset);
        await _open(tester);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'nothing overflows');
        final dialog = tester.getRect(_panel);
        expect(dialog.bottom, lessThanOrEqualTo(h - keyboard + 0.5));
        // Pinned near the top while the keyboard is up.
        expect(dialog.top, lessThan(40));
        final field = tester.getRect(find.byKey(const ValueKey('field')));
        expect(field.bottom, lessThanOrEqualTo(h - keyboard + 0.5));
      },
    );
  }

  testWidgets('without a keyboard the form is centred as usual', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _open(tester);
    await tester.pumpAndSettle();
    final dialog = tester.getRect(_panel);
    expect((dialog.center.dy - 450).abs(), lessThan(2));
  });
}
