import 'package:flutter_test/flutter_test.dart';
import 'package:ftg_ui/ftg_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('moves cardhouse.* keys to ftg.* and removes the old ones', () async {
    SharedPreferences.setMockInitialValues({
      'cardhouse.token': 'tok',
      'cardhouse.account': true,
      'cardhouse.theme.deck': 'classic',
      'newGameSettings': '{}',
    });
    final p = await SharedPreferences.getInstance();
    await migrateLegacyPrefs(p);
    expect(p.getString('ftg.token'), 'tok');
    expect(p.getBool('ftg.account'), isTrue);
    expect(p.getString('ftg.theme.deck'), 'classic');
    expect(p.getString('newGameSettings'), '{}');
    expect(p.getKeys().where((k) => k.startsWith('cardhouse.')), isEmpty);
  });

  test('keeps a value already saved under the new key', () async {
    SharedPreferences.setMockInitialValues({
      'cardhouse.name': 'old',
      'ftg.name': 'new',
    });
    final p = await SharedPreferences.getInstance();
    await migrateLegacyPrefs(p);
    expect(p.getString('ftg.name'), 'new');
    expect(p.containsKey('cardhouse.name'), isFalse);
  });

  test('ThemeSettings.load picks up an old theme', () async {
    final deck = GameThemes.decks.last.id;
    SharedPreferences.setMockInitialValues({'cardhouse.theme.deck': deck});
    final settings = ThemeSettings();
    await settings.load();
    expect(settings.deckId, deck);
  });
}
