import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game_theme.dart';
import 'legacy_prefs.dart';

/// The player's choice of deck, table and avatars, kept on this device.
class ThemeSettings extends ChangeNotifier {
  static const _kDeck = 'ftg.theme.deck';
  static const _kTable = 'ftg.theme.table';
  static const _kAvatars = 'ftg.theme.avatars';

  String deckId = foldingTableDeck.id;
  String tableId = feltTable.id;

  /// An id from [GameThemes.avatars], or null to match the table.
  String? avatarsId;

  GameThemeData _data = GameThemes.fallback;

  /// What to draw with now. Unknown ids (a theme that was removed) fall
  /// back to the Folding Table defaults.
  GameThemeData get data => _data;

  void _resolve() {
    final table = GameThemes.table(tableId);
    _data = GameThemeData(
      deck: GameThemes.deck(deckId),
      table: table,
      avatars: GameThemes.avatarsFor(avatarsId, table),
    );
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    await migrateLegacyPrefs(p);
    deckId = p.getString(_kDeck) ?? deckId;
    tableId = p.getString(_kTable) ?? tableId;
    avatarsId = p.getString(_kAvatars);
    _resolve();
    notifyListeners();
  }

  Future<void> setDeck(String id) => _set(_kDeck, id, () => deckId = id);
  Future<void> setTable(String id) => _set(_kTable, id, () => tableId = id);
  Future<void> setAvatars(String? id) =>
      _set(_kAvatars, id, () => avatarsId = id);

  /// Back to the Folding Table default theme.
  Future<void> reset() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kDeck);
    await p.remove(_kTable);
    await p.remove(_kAvatars);
    deckId = foldingTableDeck.id;
    tableId = feltTable.id;
    avatarsId = null;
    _resolve();
    notifyListeners();
  }

  bool get isDefault =>
      deckId == foldingTableDeck.id &&
      tableId == feltTable.id &&
      avatarsId == null;

  Future<void> _set(String key, String? value, VoidCallback apply) async {
    apply();
    _resolve();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    value == null ? await p.remove(key) : await p.setString(key, value);
  }
}

final themeSettings = ThemeSettings();
