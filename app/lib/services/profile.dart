import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'server.dart';

/// Who the player is. No accounts: a random id for this browser, and
/// optionally a claimed username with the secret token that proves it.
class Profile extends ChangeNotifier {
  static const _kId = 'cardhouse.clientId';
  static const _kName = 'cardhouse.name';
  static const _kToken = 'cardhouse.token';

  String clientId = '';
  String? name;
  String? token;

  bool get named => name != null && token != null;
  String get displayName => name ?? 'You';

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    clientId = p.getString(_kId) ?? '';
    if (clientId.isEmpty) {
      final r = Random.secure();
      clientId = List.generate(
        16,
        (_) => r.nextInt(16).toRadixString(16),
      ).join();
      await p.setString(_kId, clientId);
    }
    name = p.getString(_kName);
    token = p.getString(_kToken);
    notifyListeners();
  }

  /// Claims [wanted] on the server. Returns an error message, or null.
  Future<String?> claim(String wanted) async {
    try {
      final res = await http.post(
        ServerConfig.api('names'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'name': wanted.trim()}),
      );
      if (res.statusCode == 500) {
        return 'The Folding Table server had a problem (HTTP 500). Try again in a moment.';
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        return body['error'] as String? ?? 'Could not claim that name.';
      }
      name = body['name'] as String;
      token = body['token'] as String;
      final p = await SharedPreferences.getInstance();
      await p.setString(_kName, name!);
      await p.setString(_kToken, token!);
      notifyListeners();
      return null;
    } on http.ClientException {
      return "Couldn't reach the Folding Table server.";
    } catch (_) {
      return "Couldn't reach the Folding Table server.";
    }
  }

  /// Forgets the name on this device. The name stays claimed on the server,
  /// so keep the recovery code if you want it back.
  Future<void> signOut() async {
    name = null;
    token = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_kName);
    await p.remove(_kToken);
    notifyListeners();
  }

  /// Restores a name on a new device from a recovery code (`name:token`).
  Future<bool> restore(String code) async {
    final i = code.indexOf(':');
    if (i <= 0) return false;
    name = code.substring(0, i).trim();
    token = code.substring(i + 1).trim();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kName, name!);
    await p.setString(_kToken, token!);
    notifyListeners();
    return true;
  }

  String? get recoveryCode => named ? '$name:$token' : null;
}

final profile = Profile();
