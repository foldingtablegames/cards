import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/main.dart';
import 'package:ftg/services/build_info.dart';
import 'package:ftg/ui/about_screen.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the About screen shows the version, server and links (#83)', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pump();
    expect(find.byKey(const ValueKey('appVersion')), findsOneWidget);
    expect(find.text('Development build'), findsWidgets);
    expect(find.byKey(const ValueKey('serverStatus')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Open-source licenses'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Source code'), findsOneWidget);
    expect(find.text('Credits'), findsOneWidget);
    expect(find.text('Open-source licenses'), findsOneWidget);
  });

  testWidgets('the lobby\'s info button opens the About screen (#83)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FoldingTableApp());
    await tester.pump();
    await tester.tap(find.byTooltip('About Folding Table'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(AboutScreen), findsOneWidget);
  });

  test('the version label shows only off production (#84)', () {
    bool pre(String host, {bool release = true, String version = '0.2.1'}) =>
        BuildInfo.preReleaseFor(
          host: host,
          releaseMode: release,
          version: version,
        );
    expect(pre('foldingtable.cards'), isFalse);
    expect(pre('cards.example.org'), isFalse);
    expect(pre('rc.foldingtable.cards'), isTrue);
    expect(pre('localhost'), isTrue);
    expect(pre('foldingtable.cards', release: false), isTrue);
    expect(pre('foldingtable.cards', version: ''), isTrue);
  });

  testWidgets('development builds show the version label (#84)', (
    tester,
  ) async {
    await tester.pumpWidget(const FoldingTableApp());
    await tester.pump();
    expect(find.byKey(const ValueKey('versionBadge')), findsOneWidget);
  });
}
