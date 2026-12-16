import 'package:cardhouse/main.dart';
import 'package:cardhouse/session/local_session.dart';
import 'package:cardhouse/theme/game_theme.dart';
import 'package:cardhouse/theme/theme_settings.dart';
import 'package:cardhouse/ui/cards.dart';
import 'package:cardhouse/ui/table_screen.dart';
import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final deck in GameThemes.decks) {
    for (final width in [30.0, 48.0, 90.0]) {
      testWidgets('${deck.name} draws every card at ${width}px', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            home: GameTheme(
              data: GameThemes.fallback.copyWithDeck(deck),
              child: SingleChildScrollView(
                child: Wrap(
                  children: [
                    for (var id = 0; id < 52; id++)
                      PlayingCardView(card: Card.fromId(id), width: width),
                    CardBackView(width: width),
                    CardBackView(width: width, label: '12', selectable: true),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final size = tester.getSize(find.byType(PlayingCardView).first);
        expect(size, Size(width, width / cardAspect));
        expect(
          tester.getSize(find.byType(CardBackView).first),
          Size(width, width / cardAspect),
        );
      });
    }
  }

  test('default deck keeps standard red and black suits', () {
    const face = CardFaceStyle.foldingTable;
    expect(face.suitColor(Suit.hearts), face.red);
    expect(face.suitColor(Suit.diamonds), face.red);
    expect(face.suitColor(Suit.spades), face.black);
    expect(face.red, isNot(const Color(0xFFA9554A))); // not the brand red
  });

  test('settings persist and fall back for unknown ids', () async {
    final s = ThemeSettings();
    await s.load();
    expect(s.data.deck.id, 'folding-table');
    await s.setDeck('folding-table-logo');
    await s.setTable('ink');
    await s.setAvatars('shapes');
    final again = ThemeSettings();
    await again.load();
    expect(again.data.deck.back, isA<LogoBack>());
    expect(again.data.table.id, 'ink');
    expect(again.data.avatars, isA<ShapeAvatars>());
    await again.setDeck('removed-theme');
    expect(again.data.deck.id, 'folding-table');
    await again.reset();
    expect(again.isDefault, isTrue);
  });

  testWidgets('switching theme mid-game moves nothing', (tester) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final def = gameRegistry['hearts']!;
    final session = LocalSession(
      def,
      players: 4,
      level: BotLevel.normal,
      playerName: 'Me',
      botDelay: const Duration(milliseconds: 1),
    );
    Widget app(GameThemeData data) => MaterialApp(
      home: GameTheme(
        data: data,
        child: TableScreen(session: session, title: 'Hearts'),
      ),
    );
    await tester.pumpWidget(app(GameThemes.fallback));
    await tester.pump();
    const keys = [
      ValueKey('seat1'),
      ValueKey('seat2'),
      ValueKey('seat3'),
      ValueKey('status'),
      ValueKey('buttons'),
      ValueKey('hand'),
    ];
    final before = {for (final k in keys) k: tester.getRect(find.byKey(k))};
    for (final deck in GameThemes.decks) {
      for (final table in GameThemes.tables) {
        for (final avatars in GameThemes.avatars.values) {
          await tester.pumpWidget(
            app(GameThemeData(deck: deck, table: table, avatars: avatars)),
          );
          for (final k in keys) {
            expect(
              tester.getRect(find.byKey(k)),
              before[k],
              reason: '$k moved with ${deck.id}/${table.id}/${avatars.name}',
            );
          }
          expect(tester.takeException(), isNull);
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('appearance screen changes the deck', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await themeSettings.load();
    await tester.pumpWidget(const FoldingTableApp());
    await tester.tap(find.byTooltip('Cards and table'));
    await tester.pumpAndSettle();
    expect(find.text('Folding Table logo'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('deck-folding-table-logo')));
    await tester.pump();
    expect(themeSettings.deckId, 'folding-table-logo');
    await tester.tap(find.byKey(const ValueKey('table-paper')));
    await tester.pump();
    expect(themeSettings.data.table.id, 'paper');
    await tester.tap(find.text('Use the Folding Table default'));
    await tester.pump();
    expect(themeSettings.isDefault, isTrue);
  });
}
