// Draws the phone screenshots for the store listings (F-Droid now, Google
// Play later) into fastlane/metadata/android/en-US/images/phoneScreenshots/.
// It is not part of `flutter test`; run it on purpose from app/:
//
//   flutter test tool/store_screenshots_test.dart
//
// Deals are random, so each run gives new hands. Look the pictures over
// before committing them.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/main.dart';
import 'package:ftg/session/local_session.dart';
import 'package:ftg/ui/brand.dart';
import 'package:ftg/ui/table_screen.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:ftg_ui/ftg_ui.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

/// A phone held upright: 432 x 768 dp at 2.5x is 1080 x 1920 px. Google
/// Play takes nothing longer than twice the short side, so keep it 9:16.
const _size = Size(432, 768);
const _ratio = 2.5;
const _out = '../fastlane/metadata/android/en-US/images/phoneScreenshots';

Future<void> _loadFont(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await loader.load();
}

/// Real fonts instead of the test font, so text and icons draw as in the app.
Future<void> _loadFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    final material = '$flutterRoot/bin/cache/artifacts/material_fonts';
    await _loadFont('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
    await _loadFont('Roboto', [
      '$material/Roboto-Regular.ttf',
      '$material/Roboto-Medium.ttf',
    ]);
  }
  await _loadFont('Inter', [
    'assets/fonts/inter-latin-400-normal.ttf',
    'assets/fonts/inter-latin-500-normal.ttf',
    'assets/fonts/inter-latin-600-normal.ttf',
  ]);
  await _loadFont('Inter Tight', [
    'assets/fonts/inter-tight-latin-400-normal.ttf',
    'assets/fonts/inter-tight-latin-600-normal.ttf',
  ]);
  await _loadFont('Card Suits', ['assets/fonts/card-suits.ttf']);
}

final _frame = GlobalKey();

Future<void> _shoot(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 600));
  final boundary =
      _frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: _ratio);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _app(Widget home) => RepaintBoundary(
  key: _frame,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: brandTheme(),
    builder: (context, child) => GameTheme(data: themeSettings.data, child: child!),
    home: home,
  ),
);

/// Starts a game against computer players and lets them play until it is
/// the player's turn, so the picture shows a hand ready to play.
Future<void> _table(
  WidgetTester tester,
  String id,
  int players,
  String name,
) async {
  final def = gameRegistry[id]!;
  final session = LocalSession(
    def,
    players: players,
    level: BotLevel.normal,
    playerName: 'You',
    botDelay: const Duration(milliseconds: 1),
  );
  await tester.pumpWidget(
    _app(TableScreen(session: session, title: def.info.name)),
  );
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await _shoot(tester, name);
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  // A test tool, so the test-only mock is the right store here.
  // ignore: invalid_use_of_visible_for_testing_member
  setUp(() => SharedPreferences.setMockInitialValues({}));

  setUpAll(_loadFonts);

  void phone(WidgetTester tester) {
    tester.view.physicalSize = _size * _ratio;
    tester.view.devicePixelRatio = _ratio;
    const bars = FakeViewPadding(top: 24 * _ratio, bottom: 24 * _ratio);
    tester.view.padding = bars;
    tester.view.viewPadding = bars;
    addTearDown(tester.view.reset);
  }

  testWidgets('1 home', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      RepaintBoundary(key: _frame, child: const FoldingTableApp()),
    );
    await _shoot(tester, '1');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('2 hearts', (tester) async {
    phone(tester);
    await _table(tester, 'hearts', 4, '2');
  });

  testWidgets('3 cribbage', (tester) async {
    phone(tester);
    await _table(tester, 'cribbage', 2, '3');
  });

  testWidgets('4 texas holdem', (tester) async {
    phone(tester);
    await _table(tester, 'texas-holdem', 4, '4');
  });

  testWidgets('5 freecell', (tester) async {
    phone(tester);
    await _table(tester, 'freecell', 1, '5');
  });
}
