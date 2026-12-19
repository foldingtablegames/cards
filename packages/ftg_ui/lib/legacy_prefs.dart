import 'package:shared_preferences/shared_preferences.dart';

/// Moves settings saved under the project's old working title to their new
/// keys: every `cardhouse.*` key becomes `ftg.*` (sign-in, client id, name,
/// themes), so players stay signed in and keep their themes across the
/// rename. A value already saved under the new key wins. Safe to call more
/// than once. Remove in v0.3.0.
Future<void> migrateLegacyPrefs(SharedPreferences p) async {
  const oldPrefix = 'cardhouse.';
  const newPrefix = 'ftg.';
  final oldKeys = p.getKeys().where((k) => k.startsWith(oldPrefix)).toList();
  for (final oldKey in oldKeys) {
    final newKey = newPrefix + oldKey.substring(oldPrefix.length);
    final value = p.get(oldKey);
    if (value != null && !p.containsKey(newKey)) {
      switch (value) {
        case String v:
          await p.setString(newKey, v);
        case bool v:
          await p.setBool(newKey, v);
        case int v:
          await p.setInt(newKey, v);
        case double v:
          await p.setDouble(newKey, v);
        case List<Object?> v:
          await p.setStringList(newKey, v.cast<String>());
        default:
          continue; // Unknown type: leave the old key in place.
      }
    }
    await p.remove(oldKey);
  }
}
