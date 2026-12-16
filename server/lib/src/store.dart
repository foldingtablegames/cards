import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// A claimed username. Folding Table has no accounts: whoever claims a free name
/// gets a secret token, kept in their browser, that proves the name is theirs.
class PlayerRecord {
  final String name;
  final String tokenHash;
  final DateTime created;

  PlayerRecord(this.name, this.tokenHash, this.created);

  Map<String, Object?> toJson() => {
    'name': name,
    'tokenHash': tokenHash,
    'created': created.toIso8601String(),
  };

  factory PlayerRecord.fromJson(Map<String, Object?> j) => PlayerRecord(
    j['name'] as String,
    j['tokenHash'] as String,
    DateTime.parse(j['created'] as String),
  );
}

/// A player's skill in one game (TrueSkill mean and uncertainty).
class SkillRecord {
  double mu;
  double sigma;
  int games;
  int wins;
  DateTime? lastPlayed;

  SkillRecord({
    this.mu = 25,
    this.sigma = 25 / 3,
    this.games = 0,
    this.wins = 0,
    this.lastPlayed,
  });

  /// The number shown on leaderboards: a cautious estimate (mu - 3 sigma)
  /// scaled so new players start at 1000.
  int get display => (1000 + 40 * (mu - 3 * sigma)).round();

  Map<String, Object?> toJson() => {
    'mu': mu,
    'sigma': sigma,
    'games': games,
    'wins': wins,
    if (lastPlayed != null) 'lastPlayed': lastPlayed!.toIso8601String(),
  };

  factory SkillRecord.fromJson(Map<String, Object?> j) => SkillRecord(
    mu: (j['mu'] as num).toDouble(),
    sigma: (j['sigma'] as num).toDouble(),
    games: j['games'] as int,
    wins: j['wins'] as int,
    lastPlayed: j['lastPlayed'] == null
        ? null
        : DateTime.parse(j['lastPlayed'] as String),
  );
}

class HighScore {
  final String name;
  final int score;
  final DateTime at;
  HighScore(this.name, this.score, this.at);

  Map<String, Object?> toJson() => {
    'name': name,
    'score': score,
    'at': at.toIso8601String(),
  };

  factory HighScore.fromJson(Map<String, Object?> j) => HighScore(
    j['name'] as String,
    j['score'] as int,
    DateTime.parse(j['at'] as String),
  );
}

class NameTaken implements Exception {}

class BadName implements Exception {
  final String reason;
  BadName(this.reason);
}

/// Usernames, ratings and high scores, kept in memory and saved to a JSON
/// file. Plenty for a hobby server; swap for SQLite or Postgres when needed.
class Store {
  final File? file;
  final Map<String, PlayerRecord> players = {};
  final Map<String, Map<String, SkillRecord>> skills = {};
  final Map<String, List<HighScore>> highScores = {};
  Timer? _saveTimer;

  Store({this.file}) {
    final f = file;
    if (f != null && f.existsSync()) {
      final j = jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
      for (final p in (j['players'] as List? ?? const [])) {
        final r = PlayerRecord.fromJson((p as Map).cast());
        players[key(r.name)] = r;
      }
      for (final e in ((j['skills'] as Map?) ?? const {}).entries) {
        skills[e.key as String] = {
          for (final s in (e.value as Map).entries)
            s.key as String: SkillRecord.fromJson((s.value as Map).cast()),
        };
      }
      for (final e in ((j['highScores'] as Map?) ?? const {}).entries) {
        highScores[e.key as String] = [
          for (final h in e.value as List)
            HighScore.fromJson((h as Map).cast()),
        ];
      }
    }
  }

  static String key(String name) => name.trim().toLowerCase();

  static String hashToken(String token) =>
      sha256.convert(utf8.encode(token)).toString();

  static final _nameRe = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_\-]{2,19}$');

  static String? validateName(String name) {
    if (!_nameRe.hasMatch(name)) {
      return 'Use 3 to 20 letters, numbers, - or _, starting with a letter or number.';
    }
    if (name.toLowerCase().startsWith('guest') ||
        name.toLowerCase().startsWith('bot')) {
      return 'Names starting with "guest" or "bot" are reserved.';
    }
    return null;
  }

  bool isTaken(String name) => players.containsKey(key(name));

  /// Claims [name] and returns the secret token for it.
  String claim(String name) {
    final problem = validateName(name);
    if (problem != null) throw BadName(problem);
    if (isTaken(name)) throw NameTaken();
    final rng = Random.secure();
    final token = base64Url.encode(List.generate(24, (_) => rng.nextInt(256)));
    players[key(name)] = PlayerRecord(name, hashToken(token), DateTime.now());
    _scheduleSave();
    return token;
  }

  /// The player [token] belongs to, if it matches [name].
  PlayerRecord? verify(String name, String token) {
    final p = players[key(name)];
    if (p == null || p.tokenHash != hashToken(token)) return null;
    return p;
  }

  SkillRecord skill(String game, String name) => skills
      .putIfAbsent(game, () => {})
      .putIfAbsent(key(name), SkillRecord.new);

  SkillRecord? existingSkill(String game, String name) =>
      skills[game]?[key(name)];

  List<(String, SkillRecord)> leaderboard(String game, {int limit = 50}) {
    final entries = [
      for (final e in (skills[game] ?? const <String, SkillRecord>{}).entries)
        if (e.value.games > 0) (players[e.key]?.name ?? e.key, e.value),
    ]..sort((a, b) => b.$2.display.compareTo(a.$2.display));
    return entries.take(limit).toList();
  }

  void addHighScore(String game, String name, int score) {
    final list = highScores.putIfAbsent(game, () => [])
      ..add(HighScore(players[key(name)]?.name ?? name, score, DateTime.now()));
    list.sort((a, b) => b.score.compareTo(a.score));
    if (list.length > 100) list.removeRange(100, list.length);
    _scheduleSave();
  }

  void changed() => _scheduleSave();

  void _scheduleSave() {
    if (file == null) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), save);
  }

  Map<String, Object?> toJson() => {
    'players': [for (final p in players.values) p.toJson()],
    'skills': {
      for (final g in skills.entries)
        g.key: {for (final s in g.value.entries) s.key: s.value.toJson()},
    },
    'highScores': {
      for (final g in highScores.entries)
        g.key: [for (final h in g.value) h.toJson()],
    },
  };

  /// Writes to a temporary file, then renames it, so a crash mid-write
  /// never leaves a half-written store.
  void save() {
    final f = file;
    if (f == null) return;
    _saveTimer?.cancel();
    f.parent.createSync(recursive: true);
    final tmp = File('${f.path}.tmp')..writeAsStringSync(jsonEncode(toJson()));
    tmp.renameSync(f.path);
  }
}
