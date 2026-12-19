import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/main.dart';
import 'package:ftg/services/brightness.dart';
import 'package:ftg/ui/appearance_screen.dart';
import 'package:ftg/ui/brand.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => brightnessSetting.set(ThemeMode.system));

  test('the dark theme swaps the brand colours (#85)', () {
    final light = brandTheme();
    final dark = brandTheme(dark: true);
    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    expect(light.extension<BrandScheme>()!.ink, BrandColors.ink);
    expect(dark.extension<BrandScheme>()!.ink, BrandColors.paper);
    expect(dark.scaffoldBackgroundColor, BrandScheme.dark.paper);
    expect(dark.colorScheme.onSurface, BrandScheme.dark.ink);
  });

  test('the choice is kept on this device (#85)', () async {
    await brightnessSetting.set(ThemeMode.dark);
    final p = await SharedPreferences.getInstance();
    expect(p.getString('ftg.theme.mode'), 'dark');
    final fresh = BrightnessSetting();
    await fresh.load();
    expect(fresh.mode, ThemeMode.dark);
    await brightnessSetting.set(ThemeMode.system);
    expect(p.getString('ftg.theme.mode'), isNull);
  });

  testWidgets('Cards and table switches the app to dark (#85)', (
    tester,
  ) async {
    await tester.pumpWidget(const FoldingTableApp());
    await tester.pump();
    BuildContext ctx() => tester.element(find.byType(Scaffold).last);
    expect(Theme.of(ctx()).brightness, Brightness.light);

    await tester.tap(find.byTooltip('Cards and table'));
    await tester.pumpAndSettle();
    expect(find.byType(AppearanceScreen), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(brightnessSetting.mode, ThemeMode.dark);
    expect(Theme.of(ctx()).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('the lobby draws in ${dark ? 'dark' : 'light'} mode', (
      tester,
    ) async {
      await brightnessSetting.set(dark ? ThemeMode.dark : ThemeMode.light);
      await tester.pumpWidget(const FoldingTableApp());
      await tester.pump();
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, isNull);
      final theme = Theme.of(tester.element(find.byType(Scaffold).first));
      expect(
        theme.scaffoldBackgroundColor,
        dark ? BrandScheme.dark.paper : BrandScheme.light.paper,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
