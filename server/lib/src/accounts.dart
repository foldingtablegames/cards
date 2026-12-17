import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'lobby.dart';
import 'store.dart';
import 'webauthn.dart';

/// Sends one plain-text email. Supplied by the host when SMTP is set up;
/// without it, recovery emails are switched off.
typedef SendMail =
    Future<void> Function(String to, String subject, String body);

/// How the optional accounts are configured. Everything has a sensible
/// default, so a plain `dart run` works with passkeys on localhost.
class AccountConfig {
  /// The passkey relying party id (the site's domain, such as
  /// `foldingtable.cards`). When null, the domain of the page that asks is
  /// used, which suits a server that also serves the web app.
  final String? rpId;

  /// Name shown in the browser's passkey prompt.
  final String rpName;

  /// Address of the web app, used in emailed sign-in links. Email sign-in
  /// stays off without it, so a forged Origin header can never make the
  /// server email a link to someone else's site.
  final Uri? appUrl;

  final SendMail? sendMail;

  const AccountConfig({
    this.rpId,
    this.rpName = 'Folding Table',
    this.appUrl,
    this.sendMail,
  });

  bool get emailEnabled => sendMail != null && appUrl != null;
}

class _Pending {
  final String purpose; // 'register' or 'signin'
  final String origin;
  final String rpId;
  final String? name;
  final DateTime expires;
  _Pending(this.purpose, this.origin, this.rpId, this.name, this.expires);
}

class _LinkTicket {
  final String code;
  final String owner; // name key of the signed-in device that made it
  final DateTime expires;
  String? requestId; // set when a new device redeems the code
  String? label;
  String state = 'waiting'; // waiting, pending, approved, denied
  String? token; // the new device's token once approved
  _LinkTicket(this.code, this.owner, this.expires);
}

class _EmailTicket {
  final String name;
  final DateTime expires;
  _EmailTicket(this.name, this.expires);
}

/// Counts attempts per key in a sliding window, in memory only.
class RateLimiter {
  final int max;
  final Duration window;
  final Map<String, List<DateTime>> _hits = {};
  RateLimiter(this.max, this.window);

  bool allow(String key) {
    final now = DateTime.now();
    final list = _hits.putIfAbsent(key, () => [])
      ..removeWhere((t) => now.difference(t) > window);
    if (list.length >= max) return false;
    list.add(now);
    if (_hits.length > 10000) {
      _hits.removeWhere((_, v) => v.isEmpty);
    }
    return true;
  }
}

/// The optional-account API: passkeys, recovery codes, an optional recovery
/// email, device linking, profiles, friends, data export and deletion.
///
/// Privacy rules this code keeps:
/// - No email address, password, real name, IP address or platform id is
///   stored. A recovery email is kept only as a keyed hash.
/// - Dates are kept to the day.
/// - Rate limits live in memory and are forgotten within the hour.
class Accounts {
  final Store store;
  final Lobby lobby;
  final AccountConfig config;
  final Map<String, _Pending> _pending = {};
  final Map<String, _LinkTicket> _links = {};
  final Map<String, _EmailTicket> _emailTickets = {};
  final RateLimiter _signinLimit = RateLimiter(20, const Duration(minutes: 10));
  final RateLimiter _nameLimit = RateLimiter(10, const Duration(hours: 1));
  final RateLimiter _emailLimit = RateLimiter(3, const Duration(hours: 1));
  final Random _rng = Random.secure();

  Accounts(this.store, this.lobby, {this.config = const AccountConfig()});

  static const _linkAlphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

  Response _json(Object? body, {int status = 200}) => Response(
    status,
    body: jsonEncode(body),
    headers: {'content-type': 'application/json'},
  );

  Response _error(String message, {int status = 400}) =>
      _json({'error': message}, status: status);

  Future<Map<String, Object?>> _body(Request req) async {
    try {
      final j = jsonDecode(await req.readAsString());
      if (j is Map) return j.cast();
    } on FormatException {
      // Answered below.
    }
    return const {};
  }

  /// Best guess at the caller, for rate limits only. Never stored.
  String _caller(Request req) {
    final fwd = req.headers['x-forwarded-for'];
    if (fwd != null && fwd.isNotEmpty) return fwd.split(',').first.trim();
    final info = req.context['shelf.io.connection_info'];
    return info is HttpConnectionInfo ? info.remoteAddress.address : 'local';
  }

  (PlayerRecord, DeviceSession)? _auth(Map<String, Object?> b) {
    final name = b['name'], token = b['token'];
    if (name is! String || token is! String) return null;
    return store.deviceOf(name, token);
  }

  /// The page origin and passkey domain for this request, or null when the
  /// origin isn't allowed.
  (String, String)? _relyingParty(Request req) {
    final origin = req.headers['origin'];
    final host = origin == null ? null : Uri.tryParse(origin)?.host;
    if (origin == null || host == null || host.isEmpty) return null;
    final rp = config.rpId;
    if (rp == null) return (origin, host);
    if (host == rp || host.endsWith('.$rp')) return (origin, rp);
    return null;
  }

  String _challenge(String purpose, Request req, {String? name}) {
    final now = DateTime.now();
    _pending.removeWhere((_, p) => p.expires.isBefore(now));
    final rp = _relyingParty(req)!;
    final c = b64u(List.generate(32, (_) => _rng.nextInt(256)));
    _pending[c] = _Pending(
      purpose,
      rp.$1,
      rp.$2,
      name,
      now.add(const Duration(minutes: 5)),
    );
    return c;
  }

  _Pending? _takeChallenge(Object? challenge, String purpose) {
    if (challenge is! String) return null;
    final p = _pending.remove(challenge);
    if (p == null || p.purpose != purpose) return null;
    if (p.expires.isBefore(DateTime.now())) return null;
    return p;
  }

  String _linkCode() {
    final c = List.generate(
      8,
      (_) => _linkAlphabet[_rng.nextInt(_linkAlphabet.length)],
    ).join();
    return '${c.substring(0, 4)}-${c.substring(4)}';
  }

  static String _normLink(String code) =>
      Store.normalizeCode(code).replaceAll(RegExp(r'[^A-Z0-9]'), '');

  /// What the signed-in player sees about their own name and account.
  Map<String, Object?> summary(PlayerRecord p, DeviceSession current) {
    final a = p.account;
    final k = Store.key(p.name);
    return {
      'name': p.name,
      'created': p.created.toIso8601String(),
      'account': a != null,
      'devices': [
        for (final d in p.devices)
          {
            'id': d.id,
            'label': d.label,
            'added': d.added.toIso8601String(),
            'lastSeen': d.lastSeen.toIso8601String(),
            'current': identical(d, current),
          },
      ],
      if (a != null) ...{
        'since': a.since.toIso8601String(),
        'passkeys': [
          for (final pk in a.passkeys)
            {
              'id': pk.id,
              'label': pk.label,
              'added': pk.added.toIso8601String(),
              if (pk.lastUsed != null)
                'lastUsed': pk.lastUsed!.toIso8601String(),
            },
        ],
        'hasRecoveryCode': a.recoveryHash != null,
        'hasEmail': a.emailHash != null,
        'publicProfile': a.publicProfile,
        'friends': [
          for (final f in a.friends)
            if (store.players[f] case final fp?)
              {
                'name': fp.name,
                'mutual': fp.account?.friends.contains(k) ?? false,
                'online':
                    (fp.account?.friends.contains(k) ?? false) &&
                    lobby.isOnline(fp.name),
              },
        ],
        'requests': [
          for (final o in store.players.values)
            if (o.account != null &&
                o.account!.friends.contains(k) &&
                !a.friends.contains(Store.key(o.name)))
              o.name,
        ],
        'history': {
          for (final e in a.history.entries)
            e.key: [for (final pt in e.value) pt.toJson()],
        },
      },
      'ratings': _ratings(k),
    };
  }

  Map<String, Object?> _ratings(String k) => {
    for (final g in store.skills.entries)
      if (g.value[k] case final s? when s.games > 0)
        g.key: {'rating': s.display, 'games': s.games, 'wins': s.wins},
  };

  /// A player's public profile, or a short "private" answer. Profiles are
  /// opt-in: only accounts that switched theirs on show more than the name.
  Map<String, Object?>? publicProfile(String name) {
    final p = store.players[Store.key(name)];
    if (p == null) return null;
    final a = p.account;
    if (a == null || !a.publicProfile) return {'name': p.name, 'private': true};
    return {
      'name': p.name,
      'private': false,
      'since': a.since.toIso8601String(),
      'ratings': _ratings(Store.key(name)),
      'history': {
        for (final e in a.history.entries)
          e.key: [for (final pt in e.value) pt.toJson()],
      },
    };
  }

  Router routes() => Router()
    ..get(
      '/api/account/config',
      (Request _) => _json({'passkeys': true, 'email': config.emailEnabled}),
    )
    ..post('/api/account', (Request req) async {
      final me = _auth(await _body(req));
      if (me == null) return _error('Not signed in.', status: 403);
      return _json(summary(me.$1, me.$2));
    })
    // ---- Passkeys ----
    ..post('/api/account/passkey/options', (Request req) async {
      final me = _auth(await _body(req));
      if (me == null) return _error('Not signed in.', status: 403);
      if (_relyingParty(req) == null) {
        return _error('Passkeys need the official Folding Table site.');
      }
      final p = me.$1;
      final a = p.account;
      if (a != null && a.passkeys.length >= Store.maxPasskeys) {
        return _error('That is the most passkeys one account can have.');
      }
      // Pick the user handle now; the account is only made once a passkey
      // is actually saved.
      final userId = a?.id ?? store.randomToken(16);
      final challenge = _challenge('register', req, name: Store.key(p.name));
      final rp = _pending[challenge]!;
      _userIds[challenge] = userId;
      return _json({
        'challenge': challenge,
        'publicKey': {
          'challenge': challenge,
          'rp': {'id': rp.rpId, 'name': config.rpName},
          'user': {
            'id': b64u(utf8.encode(userId)),
            'name': p.name,
            'displayName': p.name,
          },
          'pubKeyCredParams': [
            {'type': 'public-key', 'alg': coseES256},
            {'type': 'public-key', 'alg': coseRS256},
          ],
          'timeout': 300000,
          'attestation': 'none',
          'authenticatorSelection': {
            'residentKey': 'required',
            'requireResidentKey': true,
            'userVerification': 'preferred',
          },
          'excludeCredentials': [
            for (final pk in a?.passkeys ?? const <Passkey>[])
              {'type': 'public-key', 'id': pk.id},
          ],
        },
      });
    })
    ..post('/api/account/passkey', (Request req) async {
      final b = await _body(req);
      final me = _auth(b);
      if (me == null) return _error('Not signed in.', status: 403);
      final pending = _takeChallenge(b['challenge'], 'register');
      final userId = _userIds.remove(b['challenge']);
      if (pending == null ||
          userId == null ||
          pending.name != Store.key(me.$1.name)) {
        return _error('That passkey request expired. Try again.');
      }
      final cred = b['credential'];
      if (cred is! Map) return _error('Missing passkey.');
      final NewCredential c;
      try {
        c = verifyRegistration(
          cred.cast(),
          challenge: b['challenge'] as String,
          origin: pending.origin,
          rpId: pending.rpId,
        );
      } on WebAuthnError catch (e) {
        return _error('The passkey could not be checked (${e.message}).');
      }
      for (final o in store.players.values) {
        if (o.account?.passkeys.any((pk) => pk.id == c.id) ?? false) {
          return _error('That passkey is already in use.');
        }
      }
      final p = me.$1;
      final firstTime = p.account == null;
      final a = p.account ??= Account(id: userId, since: DateTime.now());
      a.passkeys.add(
        Passkey(
          id: c.id,
          publicKey: b64u(c.publicKey),
          alg: c.alg,
          signCount: c.signCount,
          label: Store.cleanLabel(b['label'] as String?, 'Passkey'),
          added: DateTime.now(),
        ),
      );
      String? code;
      if (firstTime || a.recoveryHash == null) code = store.newRecoveryCode(a);
      store.changed();
      return _json({'ok': true, 'recoveryCode': ?code, ...summary(p, me.$2)});
    })
    ..post('/api/account/passkey/remove', (Request req) async {
      final b = await _body(req);
      final me = _auth(b);
      final a = me?.$1.account;
      if (me == null || a == null) return _error('Not signed in.', status: 403);
      a.passkeys.removeWhere((pk) => pk.id == b['id']);
      store.changed();
      return _json(summary(me.$1, me.$2));
    })
    ..post('/api/signin/options', (Request req) async {
      if (!_signinLimit.allow(_caller(req))) {
        return _error('Too many tries. Wait a few minutes.', status: 429);
      }
      if (_relyingParty(req) == null) {
        return _error('Passkeys need the official Folding Table site.');
      }
      final challenge = _challenge('signin', req);
      return _json({
        'challenge': challenge,
        'publicKey': {
          'challenge': challenge,
          'rpId': _pending[challenge]!.rpId,
          'timeout': 300000,
          'userVerification': 'preferred',
          'allowCredentials': <Object>[],
        },
      });
    })
    ..post('/api/signin/passkey', (Request req) async {
      final b = await _body(req);
      final pending = _takeChallenge(b['challenge'], 'signin');
      if (pending == null) return _error('That sign-in expired. Try again.');
      final cred = b['credential'];
      if (cred is! Map) return _error('Missing passkey.');
      final id = cred['id'];
      PlayerRecord? owner;
      Passkey? key;
      for (final p in store.players.values) {
        for (final pk in p.account?.passkeys ?? const <Passkey>[]) {
          if (pk.id == id) {
            owner = p;
            key = pk;
          }
        }
      }
      if (owner == null || key == null) {
        return _error(
          'That passkey isn\'t linked to a Folding Table account. It may have been removed.',
          status: 404,
        );
      }
      try {
        key.signCount = verifyAssertion(
          cred.cast(),
          challenge: b['challenge'] as String,
          origin: pending.origin,
          rpId: pending.rpId,
          publicKey: unb64u(key.publicKey),
          storedSignCount: key.signCount,
        );
      } on WebAuthnError catch (e) {
        return _error('The passkey could not be checked (${e.message}).');
      }
      key.lastUsed = DateTime.now();
      final token = store.addDevice(owner, b['label'] as String? ?? 'Device');
      return _json({'name': owner.name, 'token': token});
    })
    // ---- Recovery code ----
    ..post('/api/account/recovery', (Request req) async {
      final me = _auth(await _body(req));
      final a = me?.$1.account;
      if (me == null || a == null) return _error('Not signed in.', status: 403);
      return _json({'recoveryCode': store.newRecoveryCode(a)});
    })
    ..post('/api/signin/recovery', (Request req) async {
      final b = await _body(req);
      final name = (b['name'] as String? ?? '').trim();
      if (!_signinLimit.allow(_caller(req)) ||
          !_nameLimit.allow(Store.key(name))) {
        return _error('Too many tries. Wait a while.', status: 429);
      }
      final p = store.checkRecovery(name, b['code'] as String? ?? '');
      if (p == null) {
        return _error('That name and recovery code don\'t match.', status: 403);
      }
      // A code works once: it is replaced straight away.
      final code = store.newRecoveryCode(p.account!);
      final token = store.addDevice(p, b['label'] as String? ?? 'Device');
      return _json({'name': p.name, 'token': token, 'recoveryCode': code});
    })
    // ---- Optional recovery email ----
    ..post('/api/account/email', (Request req) async {
      final b = await _body(req);
      final me = _auth(b);
      final a = me?.$1.account;
      if (me == null || a == null) return _error('Not signed in.', status: 403);
      final email = b['email'];
      if (email == null || email == '') {
        a.emailHash = null;
      } else {
        if (!config.emailEnabled) {
          return _error('This server does not send email.');
        }
        if (email is! String ||
            !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
          return _error('That doesn\'t look like an email address.');
        }
        final other = store.byEmail(email);
        if (other != null && other != me.$1) {
          return _error('That email is already used by another account.');
        }
        a.emailHash = store.emailHash(email);
      }
      store.changed();
      return _json(summary(me.$1, me.$2));
    })
    ..post('/api/signin/email', (Request req) async {
      final b = await _body(req);
      if (!config.emailEnabled) {
        return _error('This server does not send email.');
      }
      final email = (b['email'] as String? ?? '').trim();
      if (!_signinLimit.allow(_caller(req)) ||
          !_emailLimit.allow(store.emailHash(email))) {
        return _error('Too many tries. Wait a while.', status: 429);
      }
      final p = store.byEmail(email);
      // Same answer either way, so nobody can test whether an address
      // belongs to an account.
      if (p != null) {
        final ticket = store.randomToken(24);
        _emailTickets.removeWhere((_, t) => t.expires.isBefore(DateTime.now()));
        _emailTickets[ticket] = _EmailTicket(
          Store.key(p.name),
          DateTime.now().add(const Duration(minutes: 15)),
        );
        final link = config.appUrl!.replace(
          queryParameters: {'signin': ticket},
        );
        try {
          await config.sendMail!(
            email,
            'Sign in to Folding Table',
            'Someone asked to sign in to Folding Table as ${p.name}.\n\n'
                'To sign in on that device, open this link within 15 minutes:\n'
                '$link\n\n'
                'If that wasn\'t you, ignore this email. Nothing changes '
                'unless the link is opened.\n\n'
                'Folding Table never shares or sells your details. We keep '
                'only a scrambled form of this address, used for nothing but '
                'sign-in links.',
          );
        } catch (e) {
          // Only the kind of failure: the message could include the address.
          stdout.writeln(
            '${DateTime.now().toUtc()} sign-in email failed: ${e.runtimeType}',
          );
        }
      }
      return _json({'ok': true});
    })
    ..post('/api/signin/ticket', (Request req) async {
      final b = await _body(req);
      final t = _emailTickets.remove(b['ticket']);
      final p = t == null ? null : store.players[t.name];
      if (t == null || p == null || t.expires.isBefore(DateTime.now())) {
        return _error('That sign-in link has expired. Ask for a new one.');
      }
      final token = store.addDevice(p, b['label'] as String? ?? 'Device');
      return _json({'name': p.name, 'token': token});
    })
    // ---- Linking another device ----
    ..post('/api/link/start', (Request req) async {
      final me = _auth(await _body(req));
      if (me == null) return _error('Not signed in.', status: 403);
      final now = DateTime.now();
      _links.removeWhere((_, t) => t.expires.isBefore(now));
      final code = _linkCode();
      final expires = now.add(const Duration(minutes: 5));
      _links[_normLink(code)] = _LinkTicket(
        code,
        Store.key(me.$1.name),
        expires,
      );
      return _json({'code': code, 'expires': expires.toIso8601String()});
    })
    ..post('/api/link/status', (Request req) async {
      final b = await _body(req);
      final me = _auth(b);
      if (me == null) return _error('Not signed in.', status: 403);
      final t = _links[_normLink(b['code'] as String? ?? '')];
      if (t == null ||
          t.owner != Store.key(me.$1.name) ||
          t.expires.isBefore(DateTime.now())) {
        return _json({'state': 'expired'});
      }
      return _json({'state': t.state, 'label': ?t.label});
    })
    ..post('/api/link/approve', (Request req) async {
      final b = await _body(req);
      final me = _auth(b);
      if (me == null) return _error('Not signed in.', status: 403);
      final t = _links[_normLink(b['code'] as String? ?? '')];
      if (t == null ||
          t.owner != Store.key(me.$1.name) ||
          t.state != 'pending' ||
          t.expires.isBefore(DateTime.now())) {
        return _error('That link request has expired.');
      }
      if (b['approve'] == true) {
        t.token = store.addDevice(me.$1, t.label ?? 'Device');
        t.state = 'approved';
      } else {
        t.state = 'denied';
      }
      return _json(summary(me.$1, me.$2));
    })
    ..post('/api/link/redeem', (Request req) async {
      final b = await _body(req);
      if (!_signinLimit.allow(_caller(req))) {
        return _error('Too many tries. Wait a few minutes.', status: 429);
      }
      final t = _links[_normLink(b['code'] as String? ?? '')];
      if (t == null ||
          t.state != 'waiting' ||
          t.expires.isBefore(DateTime.now())) {
        return _error(
          'That code didn\'t work. Codes last 5 minutes and work once.',
        );
      }
      t
        ..requestId = store.randomToken(24)
        ..label = Store.cleanLabel(b['label'] as String?)
        ..state = 'pending';
      return _json({
        'request': t.requestId,
        'name': store.players[t.owner]?.name,
      });
    })
    ..post('/api/link/claim', (Request req) async {
      final b = await _body(req);
      final req0 = b['request'];
      _LinkTicket? t;
      for (final x in _links.values) {
        if (x.requestId != null && x.requestId == req0) t = x;
      }
      if (t == null || t.expires.isBefore(DateTime.now())) {
        return _json({'state': 'expired'});
      }
      if (t.state == 'approved') {
        _links.remove(_normLink(t.code));
        return _json({
          'state': 'approved',
          'name': store.players[t.owner]?.name,
          'token': t.token,
        });
      }
      if (t.state == 'denied') _links.remove(_normLink(t.code));
      return _json({'state': t.state});
    })
    // ---- Devices, profile, friends ----
    ..post('/api/account/device/remove', (Request req) async {
      final b = await _body(req);
      final me = _auth(b);
      if (me == null) return _error('Not signed in.', status: 403);
      me.$1.devices.removeWhere((d) => d.id == b['id']);
      store.changed();
      return _json(summary(me.$1, me.$2));
    })
    ..post('/api/account/profile', (Request req) async {
      final b = await _body(req);
      final me = _auth(b);
      final a = me?.$1.account;
      if (me == null || a == null) return _error('Not signed in.', status: 403);
      if (b['public'] is bool) a.publicProfile = b['public'] as bool;
      store.changed();
      return _json(summary(me.$1, me.$2));
    })
    ..post('/api/friends/add', (Request req) async {
      final b = await _body(req);
      final me = _auth(b);
      final a = me?.$1.account;
      if (me == null || a == null) {
        return _error('Friends lists come with an account.', status: 403);
      }
      final f = store.players[Store.key(b['friend'] as String? ?? '')];
      if (f == null || f.account == null) {
        return _error('There\'s no account with that name.', status: 404);
      }
      if (f == me.$1) return _error('That\'s you!');
      if (a.friends.length >= 200) return _error('Your friends list is full.');
      a.friends.add(Store.key(f.name));
      store.changed();
      return _json(summary(me.$1, me.$2));
    })
    ..post('/api/friends/remove', (Request req) async {
      final b = await _body(req);
      final me = _auth(b);
      final a = me?.$1.account;
      if (me == null || a == null) return _error('Not signed in.', status: 403);
      final k = Store.key(b['friend'] as String? ?? '');
      a.friends.remove(k);
      // Removing also turns down their request, so it stops showing.
      store.players[k]?.account?.friends.remove(Store.key(me.$1.name));
      store.changed();
      return _json(summary(me.$1, me.$2));
    })
    // ---- Your data ----
    ..post('/api/account/export', (Request req) async {
      final me = _auth(await _body(req));
      if (me == null) return _error('Not signed in.', status: 403);
      return _json(store.export(me.$1));
    })
    ..post('/api/account/delete', (Request req) async {
      final me = _auth(await _body(req));
      if (me == null) return _error('Not signed in.', status: 403);
      final name = me.$1.name;
      store.deleteName(name);
      lobby.forget(name);
      return _json({'ok': true});
    })
    ..get('/api/players/<name>', (Request _, String name) {
      final p = publicProfile(name);
      if (p == null) return _error('No such player.', status: 404);
      return _json(p);
    });

  final Map<String, String> _userIds = {};
}
