import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/ui/orientation.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// Phones stay upright; tablets rotate freely (issue #72).
void main() {
  late List<Object?> calls;

  setUp(() {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations') {
            calls.add(call.arguments);
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> show(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: PhoneOrientation(child: SizedBox())),
    );
  }

  // TargetPlatformVariant.mobile() also has Fuchsia, which the lock skips.
  final phones = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  const portraitOnly = [
    'DeviceOrientation.portraitUp',
    'DeviceOrientation.portraitDown',
  ];

  testWidgets('a phone is locked to portrait', (tester) async {
    await show(tester, const Size(412, 915));
    expect(calls, [portraitOnly]);
  }, variant: phones);

  testWidgets('a phone on its side is locked too', (tester) async {
    await show(tester, const Size(915, 412));
    expect(calls, [portraitOnly]);
  }, variant: phones);

  testWidgets('a tablet rotates freely', (tester) async {
    await show(tester, const Size(800, 1280));
    expect(calls, [<String>[]]);
  }, variant: phones);

  testWidgets('a foldable unlocks when unfolded', (tester) async {
    await show(tester, const Size(412, 915));
    tester.view.physicalSize = const Size(884, 1104);
    await tester.pump();
    expect(calls, [portraitOnly, <String>[]]);
  }, variant: phones);

  testWidgets('desktop builds are left alone', (tester) async {
    await show(tester, const Size(412, 915));
    expect(calls, isEmpty);
  }, variant: TargetPlatformVariant.desktop());
}
