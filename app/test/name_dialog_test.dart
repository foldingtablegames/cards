import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/ui/name_dialog.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

Widget _app() => MaterialApp(
  home: Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => showNameDialog(context),
        child: const Text('open'),
      ),
    ),
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => debugPasskeysSupported = null);

  testWidgets('without passkeys, the dialog only asks for a name', (
    tester,
  ) async {
    debugPasskeysSupported = false;
    await tester.pumpWidget(_app());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a username'), findsOneWidget);
    expect(find.byKey(const ValueKey('withPasskey')), findsNothing);
    expect(find.text('Claim name'), findsOneWidget);
  });

  testWidgets('a name and a passkey can be chosen in one step (#89)', (
    tester,
  ) async {
    debugPasskeysSupported = true;
    await tester.pumpWidget(_app());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final box = find.byKey(const ValueKey('withPasskey'));
    expect(box, findsOneWidget);
    // Optional: off until the player ticks it.
    expect(tester.widget<CheckboxListTile>(box).value, isFalse);
    expect(find.text('Claim name'), findsOneWidget);
    await tester.tap(box);
    await tester.pump();
    expect(tester.widget<CheckboxListTile>(box).value, isTrue);
    expect(find.text('Claim name and create passkey'), findsOneWidget);
  });

  testWidgets('the dialog stays readable above a phone keyboard (#90)', (
    tester,
  ) async {
    debugPasskeysSupported = true;
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final panel = tester.getRect(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(panel.bottom, lessThanOrEqualTo(640 - 280 + 0.5));
    final field = tester.getRect(find.byType(TextField));
    expect(field.bottom, lessThanOrEqualTo(640 - 280 + 0.5));
  });
}
