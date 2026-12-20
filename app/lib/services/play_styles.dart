import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:http/http.dart' as http;

import 'server.dart';

/// The play styles for poker computer players (#96): the server's, so games
/// against the computer follow the same `play-styles.conf` the server's
/// administrator set, or the built-in styles when the server can't be
/// reached. Loaded once per run.
abstract final class PlayStyles {
  static Future<PlayStyleBook>? _loading;

  /// Replaced in tests, which have no server.
  @visibleForTesting
  static Future<PlayStyleBook> Function() fetch = _fetch;

  static Future<PlayStyleBook> load() => _loading ??= fetch();

  @visibleForTesting
  static void reset() {
    _loading = null;
    fetch = _fetch;
  }

  static Future<PlayStyleBook> _fetch() async {
    try {
      final res = await http
          .get(ServerConfig.api('play-styles'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return PlayStyleBook.builtIn;
      return fromJson(jsonDecode(res.body) as Map<String, Object?>);
    } catch (_) {
      return PlayStyleBook.builtIn;
    }
  }

  /// Reads the server's `/api/play-styles` answer.
  static PlayStyleBook fromJson(Map<String, Object?> j) {
    final styles = {
      for (final s in (j['styles'] as List? ?? const []))
        if (s is Map)
          (s['id'] as String? ?? ''): PlayStyle.fromJson(
            s.cast<String, Object?>(),
          ),
    }..remove('');
    if (styles.isEmpty) return PlayStyleBook.builtIn;
    return PlayStyleBook(
      styles,
      rotation: [for (final r in (j['rotation'] as List? ?? const [])) '$r'],
    );
  }
}
