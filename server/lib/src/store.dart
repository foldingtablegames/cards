import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// One device (browser or app) that may speak for a name. The secret
/// token lives only on that device; the server keeps its SHA-256 hash.
class DeviceSession {
  final String id;
  final String tokenHash;
  String label;
  final DateTime added;

  /// The day this device was last used, kept to the day on purpose.
  DateTime lastSeen;

  DeviceSession(this.id, this.tokenHash, this.label, this.added, this.lastSeen);

  Map<String, Object?> toJson() => {
    'id': id,
    'tokenHash': tokenHash,
    'label': label,
    'added': _day(added),
    'lastSeen': _day(lastSeen),
  };

  factory DeviceSession.fromJson(Map<String, Object?> j) => DeviceSession(
    j['id'] as String,
    j['tokenHash'] as String,
    j['label'] as String? ?? 'Device',
    DateTime.parse(j['added'] as String),
    DateTime.parse(j['lastSeen'] as String),
  );
}

/// A passkey registered for an account. Only the public key is stored.
class Passkey {
  final String id; // base64url credential id
  final String publicKey; // base64url COSE_Key
  final int alg;
  int signCount;
  String label;
  final DateTime added;
  DateTime? lastUsed;

  Passkey({
    required this.id,
    required this.publicKey,
    required this.alg,
    required this.signCount,
    required this.label,
    required this.added,
    this.lastUsed,
  });

  Map<String, Object?> toJson() => {
    'id': id,
    'publicKey': publicKey,
    'alg': alg,
    'signCount': signCount,
    'label': label,
    'added': _day(added),
    if (lastUsed != null) 'lastUsed': _day(lastUsed!),
  };

  factory Passkey.fromJson(Map<String, Object?> j) => Passkey(
    id: j['id'] as String,
    publicKey: j['publicKey'] as String,
    alg: j['alg'] as int,
    signCount: j['signCount'] as int? ?? 0,
    label: j['label'] as String? ?? 'Passkey',
    added: DateTime.parse(j['added'] as String),
    lastUsed: j['lastUsed'] == null
        ? null
        : DateTime.parse(j['lastUsed'] as String),
  );
}

/// One point in an account's rating history.
class RatingPoint {
  final DateTime at;
  final int rating;
  RatingPoint(this.at, this.rating);
  List<Object> toJson() => [at.toIso8601String(), rating];
  factory RatingPoint.fromJson(List j) =>
      RatingPoint(DateTime.parse(j[0] as String), j[1] as int);
}

/// What an optional account adds to a claimed name. No email address,
/// password, real name or platform id is ever stored.
class Account {
  /// Random id, used as the passkey "user handle". Not derived from anything.
  final String id;
  final DateTime since;
  final List<Passkey> passkeys;

  /// SHA-256 of the recovery code; null once used up and not replaced.
  String? recoveryHash;

  /// Keyed hash (HMAC-SHA256) of a recovery email, if the player added one.
  /// The address itself is never stored.
  String? emailHash;

  /// Off by default: a profile page with ratings and history only shows to
  /// others when the player switches it on.
  bool publicProfile;

  /// Names (lower case) this player has added as friends. Two players who
  /// added each other are friends.
  final Set<String> friends;

  /// Rating after each rated game, per game, newest last.
  final Map<String, List<RatingPoint>> history;

  Account({
    required this.id,
    required this.since,
    List<Passkey>? passkeys,
    this.recoveryHash,
    this.emailHash,
    this.publicProfile = false,
    Set<String>? friends,
    Map<String, List<RatingPoint>>? history,
  }) : passkeys = passkeys ?? [],
       friends = friends ?? {},
       history = history ?? {};

  Map<String, Object?> toJson() => {
    'id': id,
    'since': _day(since),
    'passkeys': [for (final p in passkeys) p.toJson()],
    if (recoveryHash != null) 'recoveryHash': recoveryHash,
    if (emailHash != null) 'emailHash': emailHash,
    'publicProfile': publicProfile,
    'friends': friends.toList(),
    'history': {
      for (final e in history.entries)
        e.key: [for (final p in e.value) p.toJson()],
    },
  };

  factory Account.fromJson(Map<String, Object?> j) => Account(
    id: j['id'] as String,
    since: DateTime.parse(j['since'] as String),
    passkeys: [
      for (final p in j['passkeys'] as List? ?? const [])
        Passkey.fromJson((p as Map).cast()),
    ],
    recoveryHash: j['recoveryHash'] as String?,
    emailHash: j['emailHash'] as String?,
    publicProfile: j['publicProfile'] as bool? ?? false,
    friends: {for (final f in j['friends'] as List? ?? const []) f as String},
    history: {
      for (final e in ((j['history'] as Map?) ?? const {}).entries)
        e.key as String: [
          for (final p in e.value as List) RatingPoint.fromJson(p as List),
        ],
    },
  );
}

/// A claimed username. Claiming a name needs no account: whoever claims a
/// free name gets a secret token, kept on their device, that proves the name
/// is theirs. Upgrading to an optional [Account] adds passkeys, device
/// linking and recovery so the name follows the player across devices.
class PlayerRecord {
  final String name;
  final DateTime created;
  final List<DeviceSession> devices;
  Account? account;

  PlayerRecord(
    this.name,
    this.created, {
    List<DeviceSession>? devices,
    this.account,
  }) : devices = devices ?? [];

  Map<String, Object?> toJson() => {
    'name': name,
    'created': created.toIso8601String(),
    'devices': [for (final d in devices) d.toJson()],
    if (account != null) 'account': account!.toJson(),
  };

  factory PlayerRecord.fromJson(Map<String, Object?> j) {
    final created = DateTime.parse(j['created'] as String);
    final devices = [
      for (final d in j['devices'] as List? ?? const [])
        DeviceSession.fromJson((d as Map).cast()),
    ];
    // Stores from before devices existed had one token per name.
    if (devices.isEmpty && j['tokenHash'] is String) {
      devices.add(
        DeviceSession(
          'd0',
          j['tokenHash'] as String,
          'First device',
          created,
          created,
        ),
      );
    }
    return PlayerRecord(
      j['name'] as String,
      created,
      devices: devices,
      account: j['account'] == null
          ? null
          : Account.fromJson((j['account'] as Map).cast()),
    );
  }
}

String _day(DateTime t) => t.toUtc().toIso8601String().substring(0, 10);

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

/// Usernames, ratings, high scores and optional accounts, kept in memory
/// and saved to a JSON file. Plenty for a hobby server; swap for SQLite or
/// Postgres when needed.
class Store {
  final File? file;

  /// Server secret for keyed hashes (recovery emails). Never leaves the
  /// server and is not stored in the data file.
  final List<int> secret;
  final Map<String, PlayerRecord> players = {};
  final Map<String, Map<String, SkillRecord>> skills = {};
  final Map<String, List<HighScore>> highScores = {};
  Timer? _saveTimer;
  final Random _rng = Random.secure();

  /// Most devices one name can have signed in at once.
  static const maxDevices = 20;

  /// Most passkeys one account can have.
  static const maxPasskeys = 10;

  /// Rating history points kept per game.
  static const maxHistory = 500;

  Store({this.file, List<int>? secret})
    : secret =
          secret ?? List.generate(32, (_) => Random.secure().nextInt(256)) {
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

  String randomToken([int bytes = 24]) =>
      base64Url.encode(List.generate(bytes, (_) => _rng.nextInt(256)));

  /// Claims [name] and returns the secret token for this device.
  String claim(String name, {String label = 'First device'}) {
    final problem = validateName(name);
    if (problem != null) throw BadName(problem);
    if (isTaken(name)) throw NameTaken();
    final p = PlayerRecord(name, DateTime.now());
    players[key(name)] = p;
    return addDevice(p, label);
  }

  /// Signs a new device in to [p] and returns its token.
  String addDevice(PlayerRecord p, String label) {
    final token = randomToken();
    final now = DateTime.now();
    if (p.devices.length >= maxDevices) {
      p.devices.sort((a, b) => a.lastSeen.compareTo(b.lastSeen));
      p.devices.removeRange(0, p.devices.length - maxDevices + 1);
    }
    p.devices.add(
      DeviceSession(
        randomToken(6),
        hashToken(token),
        cleanLabel(label),
        now,
        now,
      ),
    );
    _scheduleSave();
    return token;
  }

  static String cleanLabel(String? label, [String fallback = 'Device']) {
    final t = (label ?? '').replaceAll(RegExp(r'[\x00-\x1f]'), '').trim();
    if (t.isEmpty) return fallback;
    return t.length > 40 ? t.substring(0, 40) : t;
  }

  /// The player [token] belongs to, if it matches [name].
  PlayerRecord? verify(String name, String token) => deviceOf(name, token)?.$1;

  /// The player and the device [token] signs in, if it matches [name].
  (PlayerRecord, DeviceSession)? deviceOf(String name, String token) {
    final p = players[key(name)];
    if (p == null || token.isEmpty) return null;
    final h = hashToken(token);
    for (final d in p.devices) {
      if (d.tokenHash == h) {
        final today = DateTime.now();
        if (_day(d.lastSeen) != _day(today)) {
          d.lastSeen = today;
          _scheduleSave();
        }
        return (p, d);
      }
    }
    return null;
  }

  // ---- Accounts ----

  PlayerRecord? byAccountId(String id) {
    for (final p in players.values) {
      if (p.account?.id == id) return p;
    }
    return null;
  }

  /// Turns a claimed name into an account (no-op if it already is one).
  Account upgrade(PlayerRecord p) {
    final a = p.account ??= Account(id: randomToken(16), since: DateTime.now());
    _scheduleSave();
    return a;
  }

  static const _codeAlphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

  /// Makes a fresh recovery code for [a], replacing any old one. Returns it;
  /// only its hash is kept. 20 characters from a 32-letter alphabet is 100
  /// bits, far beyond guessing even without the rate limits.
  String newRecoveryCode(Account a) {
    final chars = List.generate(
      20,
      (_) => _codeAlphabet[_rng.nextInt(_codeAlphabet.length)],
    ).join();
    final code = [
      for (var i = 0; i < 20; i += 5) chars.substring(i, i + 5),
    ].join('-');
    a.recoveryHash = hashToken(normalizeCode(code));
    _scheduleSave();
    return code;
  }

  static String normalizeCode(String code) => code
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z0-9]'), '')
      .replaceAll('O', '0')
      .replaceAll('I', '1');

  /// The account [code] recovers, if [name] has an account with that code.
  PlayerRecord? checkRecovery(String name, String code) {
    final p = players[key(name)];
    final h = p?.account?.recoveryHash;
    if (h == null) return null;
    return h == hashToken(normalizeCode(code)) ? p : null;
  }

  /// Keyed hash of an email address. Lets the server find an account from
  /// an address the player types, without storing the address.
  String emailHash(String email) => Hmac(
    sha256,
    secret,
  ).convert(utf8.encode(email.trim().toLowerCase())).toString();

  PlayerRecord? byEmail(String email) {
    final h = emailHash(email);
    for (final p in players.values) {
      if (p.account?.emailHash == h) return p;
    }
    return null;
  }

  /// Records [rating] in an account's history after a rated game.
  void addHistory(String game, String name, int rating) {
    final a = players[key(name)]?.account;
    if (a == null) return;
    final list = a.history.putIfAbsent(game, () => [])
      ..add(RatingPoint(DateTime.now(), rating));
    if (list.length > maxHistory) list.removeRange(0, list.length - maxHistory);
    _scheduleSave();
  }

  /// Everything the server holds about [p], for "Download my data".
  Map<String, Object?> export(PlayerRecord p) {
    final k = key(p.name);
    final a = p.account;
    return {
      'about': 'Everything the Folding Table server stores about ${p.name}.',
      'exported': DateTime.now().toUtc().toIso8601String(),
      'name': p.name,
      'created': p.created.toIso8601String(),
      'devices': [
        for (final d in p.devices)
          {
            'label': d.label,
            'added': _day(d.added),
            'lastSeen': _day(d.lastSeen),
          },
      ],
      if (a != null)
        'account': {
          'since': _day(a.since),
          'passkeys': [
            for (final pk in a.passkeys)
              {
                'label': pk.label,
                'added': _day(pk.added),
                if (pk.lastUsed != null) 'lastUsed': _day(pk.lastUsed!),
                'publicKey': pk.publicKey,
              },
          ],
          'hasRecoveryCode': a.recoveryHash != null,
          'hasRecoveryEmail': a.emailHash != null,
          'publicProfile': a.publicProfile,
          'friends': [for (final f in a.friends) players[f]?.name ?? f],
          'ratingHistory': {
            for (final e in a.history.entries)
              e.key: [for (final pt in e.value) pt.toJson()],
          },
        },
      'ratings': {
        for (final g in skills.entries)
          if (g.value[k] case final s?) g.key: s.toJson(),
      },
      'highScores': {
        for (final g in highScores.entries)
          if (g.value.where((h) => key(h.name) == k).toList() case final l
              when l.isNotEmpty)
            g.key: [for (final h in l) h.toJson()],
      },
    };
  }

  /// Deletes [name] and everything tied to it: devices, account, passkeys,
  /// ratings, rating history, high scores and friend links. The name becomes
  /// free to claim again.
  void deleteName(String name) {
    final k = key(name);
    players.remove(k);
    for (final g in skills.values) {
      g.remove(k);
    }
    for (final l in highScores.values) {
      l.removeWhere((h) => key(h.name) == k);
    }
    for (final p in players.values) {
      p.account?.friends.remove(k);
    }
    save();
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
