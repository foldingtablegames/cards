import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

/// Light, dark, or whatever the device uses, kept on this device (#85).
class BrightnessSetting extends ChangeNotifier {
  static const _key = 'ftg.theme.mode';

  ThemeMode _mode = ThemeMode.system;
  ThemeMode get mode => _mode;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final saved = p.getString(_key);
    _mode = ThemeMode.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => ThemeMode.system,
    );
    notifyListeners();
  }

  Future<void> set(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    if (mode == ThemeMode.system) {
      await p.remove(_key);
    } else {
      await p.setString(_key, mode.name);
    }
  }
}

final brightnessSetting = BrightnessSetting();
