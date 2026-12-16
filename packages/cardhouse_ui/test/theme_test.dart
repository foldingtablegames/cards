import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_ui/cardhouse_ui.dart';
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
}
