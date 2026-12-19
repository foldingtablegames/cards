import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/services/dev_build.dart';
import 'package:ftg/services/play_styles.dart';
import 'package:ftg/ui/game_screen.dart';
import 'package:ftg/ui/play_style_editor.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PlayStyles.reset();
    PlayStyles.fetch = () async => PlayStyleBook.builtIn;
  });
  tearDown(PlayStyles.reset);

  test('the editor only shows on development and candidate copies', () {
    bool dev(String host, {bool release = true}) =>
        developmentBuildFor(host: host, releaseMode: release);
    expect(dev('foldingtable.cards'), isFalse);
    expect(dev('www.foldingtable.cards'), isFalse);
    expect(dev('rc.foldingtable.cards'), isTrue);
    expect(dev('localhost'), isTrue);
    expect(dev('foldingtable.cards', release: false), isTrue);
  });

  test("reads the server's play styles", () {
    final b = PlayStyles.fromJson({
      'rotation': ['b', 'a'],
      'styles': [
        PlayStyle('a', values: const {'hands.tightness': 0.9}).toJson(),
        PlayStyle('b', name: 'Bee').toJson(),
      ],
    });
    expect(b.rotation, ['b', 'a']);
    expect(b.forSeat(1).name, 'Bee');
    expect(b.styles['a']!.tightness, 0.9);
    expect(PlayStyles.fromJson({}).styles, PlayStyleBook.builtIn.styles);
  });

  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: child));
    await tester.pumpAndSettle();
  }

  testWidgets("Hold'em setup has the play style editor; Hearts does not", (
    tester,
  ) async {
    await show(tester, GameScreen(game: gameInfo('texas-holdem')));
    expect(find.text('Computer play styles'), findsOneWidget);
    await show(tester, GameScreen(game: gameInfo('hearts')));
    expect(find.text('Computer play styles'), findsNothing);
  });

  testWidgets('picking and tweaking a style changes only that seat', (
    tester,
  ) async {
    var overrides = <int, PlayStyle>{};
    final book = PlayStyleBook.builtIn;
    await show(
      tester,
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => SingleChildScrollView(
            child: PlayStyleEditor(
              book: book,
              seats: const [(1, 'Ada'), (2, 'Bo')],
              overrides: overrides,
              onChanged: (o) => setState(() => overrides = o),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Shark'), findsOneWidget);
    expect(find.text('Rock'), findsOneWidget);

    // Seat 1 becomes a Maniac.
    await tester.tap(find.byKey(const ValueKey('stylePick1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maniac').last);
    await tester.pumpAndSettle();
    expect(overrides.keys, [1]);
    expect(overrides[1]!.id, 'maniac');

    // Tweak seat 2's aggression.
    await tester.tap(find.byKey(const ValueKey('styleSeat2')));
    await tester.pumpAndSettle();
    final slider = find.byKey(
      const ValueKey('styleSlider2-betting.aggression'),
    );
    await tester.ensureVisible(slider);
    await tester.drag(slider, const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(overrides[2]!.id, 'rock');
    expect(
      overrides[2]!.aggression,
      greaterThan(book.styles['rock']!.aggression),
    );
    expect(find.textContaining('Tweaked.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('stylesReset')));
    await tester.pumpAndSettle();
    expect(overrides, isEmpty);
  });
}
