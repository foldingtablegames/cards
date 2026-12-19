import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cardhouse_server/cardhouse_server.dart';
import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart' as pc;
import 'package:shelf/shelf.dart' as shelf;
import 'package:test/test.dart';

const origin = 'https://play.example.org';
const rpId = 'play.example.org';

/// Plays the part of a passkey provider: one P-256 key, like a real one.
class FakeAuthenticator {
  final pc.ECPrivateKey priv;
  final pc.ECPublicKey pub;
  final Uint8List credId;
  String rp;
  String? userHandle;
  int counter = 0;

  FakeAuthenticator._(this.priv, this.pub, this.credId, this.rp);

  factory FakeAuthenticator({String rp = rpId}) {
    final rnd = pc.FortunaRandom()
      ..seed(
        pc.KeyParameter(
          Uint8List.fromList(
            List.generate(32, (_) => Random.secure().nextInt(256)),
          ),
        ),
      );
    final gen = pc.ECKeyGenerator()
      ..init(
        pc.ParametersWithRandom(
          pc.ECKeyGeneratorParameters(pc.ECCurve_secp256r1()),
          rnd,
        ),
      );
    final pair = gen.generateKeyPair();
    return FakeAuthenticator._(
      pair.privateKey,
      pair.publicKey,
      Uint8List.fromList(List.generate(16, (i) => Random().nextInt(256))),
      rp,
    );
  }

  static Uint8List _bytes(BigInt v) {
    final out = Uint8List(32);
    for (var i = 31; i >= 0; i--) {
      out[i] = (v & BigInt.from(0xff)).toInt();
      v >>= 8;
    }
    return out;
  }

  Uint8List get cose => cborEncode({
    1: 2,
    3: -7,
    -1: 1,
    -2: _bytes(pub.Q!.x!.toBigInteger()!),
    -3: _bytes(pub.Q!.y!.toBigInteger()!),
  });

  Uint8List _authData({bool attested = false}) {
    final b = BytesBuilder()
      ..add(sha256.convert(utf8.encode(rp)).bytes)
      ..addByte(attested ? 0x45 : 0x05)
      ..add([0, 0, 0, counter]);
    if (attested) {
      b
        ..add(List.filled(16, 0))
        ..add([credId.length >> 8, credId.length & 0xff])
        ..add(credId)
        ..add(cose);
    }
    return b.toBytes();
  }

  static String _clientData(String type, String challenge, String origin) =>
      b64u(
        utf8.encode(
          jsonEncode({'type': type, 'challenge': challenge, 'origin': origin}),
        ),
      );

  Map<String, Object?> create(
    Map<String, Object?> options, {
    String o = origin,
  }) {
    final pk = options['publicKey'] as Map;
    userHandle = pk['user']['id'] as String;
    return {
      'id': b64u(credId),
      'rawId': b64u(credId),
      'type': 'public-key',
      'response': {
        'clientDataJSON': _clientData(
          'webauthn.create',
          pk['challenge'] as String,
          o,
        ),
        'attestationObject': b64u(
          cborEncode({
            'fmt': 'none',
            'attStmt': <Object, Object>{},
            'authData': _authData(attested: true),
          }),
        ),
      },
    };
  }

  Map<String, Object?> get(Map<String, Object?> options, {String o = origin}) {
    final pk = options['publicKey'] as Map;
    final cd = _clientData('webauthn.get', pk['challenge'] as String, o);
    final auth = _authData();
    final msg = Uint8List.fromList([
      ...auth,
      ...sha256.convert(unb64u(cd)).bytes,
    ]);
    final signer = pc.Signer('SHA-256/ECDSA')
      ..init(
        true,
        pc.ParametersWithRandom(
          pc.PrivateKeyParameter(priv),
          pc.FortunaRandom()
            ..seed(pc.KeyParameter(Uint8List.fromList(List.filled(32, 7)))),
        ),
      );
    final sig = signer.generateSignature(msg) as pc.ECSignature;
    return {
      'id': b64u(credId),
      'rawId': b64u(credId),
      'type': 'public-key',
      'response': {
        'clientDataJSON': cd,
        'authenticatorData': b64u(auth),
        'signature': b64u(_der(sig.r, sig.s)),
        'userHandle': userHandle,
      },
    };
  }

  static List<int> _der(BigInt r, BigInt s) {
    List<int> integer(BigInt v) {
      var b = _bytes(v).toList();
      while (b.length > 1 && b[0] == 0 && b[1] < 0x80) {
        b = b.sublist(1);
      }
      if (b[0] >= 0x80) b = [0, ...b];
      return [0x02, b.length, ...b];
    }

    final body = [...integer(r), ...integer(s)];
    return [0x30, body.length, ...body];
  }
}

void main() {
  late Lobby lobby;
  late shelf.Handler handler;
  final sent = <(String, String)>[];

  setUp(() {
    sent.clear();
    lobby = Lobby(Store(), startTicker: false);
    handler = buildHandler(
      lobby,
      accounts: AccountConfig(
        appUrl: Uri.parse('$origin/'),
        sendMail: (to, subject, body) async => sent.add((to, body)),
      ),
    );
  });
  tearDown(() => lobby.close());

  Future<(int, Map<String, Object?>)> post(
    String path,
    Map<String, Object?> body, {
    String? from = origin,
  }) async {
    final res = await handler(
      shelf.Request(
        'POST',
        Uri.parse('http://localhost$path'),
        headers: {'content-type': 'application/json', 'origin': ?from},
        body: jsonEncode(body),
      ),
    );
    return (
      res.statusCode,
      (jsonDecode(await res.readAsString()) as Map).cast<String, Object?>(),
    );
  }

  Future<Map<String, Object?>> claim(String name) async {
    final (code, body) = await post('/api/names', {
      'name': name,
      'label': 'Test browser',
    });
    expect(code, 200);
    return {'name': name, 'token': body['token']};
  }

  Future<(FakeAuthenticator, String)> addPasskey(
    Map<String, Object?> me,
  ) async {
    final auth = FakeAuthenticator();
    final (_, options) = await post('/api/account/passkey/options', me);
    final (code, body) = await post('/api/account/passkey', {
      ...me,
      'challenge': options['challenge'],
      'credential': auth.create(options),
      'label': 'Test passkey',
    });
    expect(code, 200, reason: '$body');
    return (auth, body['recoveryCode'] as String);
  }

  test('CBOR round-trips the shapes passkeys use', () {
    final v = {
      1: 2,
      -7: -300,
      'a': Uint8List.fromList([1, 2, 3]),
      'l': [1, 'x', true, null],
      'big': 70000,
    };
    final back = Cbor.decode(cborEncode(v)) as Map;
    expect(back[1], 2);
    expect(back[-7], -300);
    expect(back['a'], [1, 2, 3]);
    expect(back['l'], [1, 'x', true, null]);
    expect(back['big'], 70000);
    expect(
      () => Cbor.decode(Uint8List.fromList([0x5f])),
      throwsA(isA<WebAuthnError>()),
    );
  });

  test(
    'a name upgrades to an account with a passkey and signs in elsewhere',
    () async {
      final me = await claim('alice');
      final (auth, recovery) = await addPasskey(me);
      expect(recovery, matches(RegExp(r'^[A-Z0-9]{5}(-[A-Z0-9]{5}){3}$')));

      final (_, summary) = await post('/api/account', me);
      expect(summary['account'], true);
      expect((summary['passkeys'] as List).single['label'], 'Test passkey');
      expect(summary['publicProfile'], false);

      // Another browser: sign in with the passkey alone (no name typed).
      final (_, options) = await post('/api/signin/options', {});
      final (code, body) = await post('/api/signin/passkey', {
        'challenge': options['challenge'],
        'credential': auth.get(options),
        'label': 'Phone',
      });
      expect(code, 200, reason: '$body');
      expect(body['name'], 'alice');
      final phone = {'name': 'alice', 'token': body['token']};
      final (_, s2) = await post('/api/account', phone);
      expect((s2['devices'] as List).map((d) => (d as Map)['label']), [
        'Test browser',
        'Phone',
      ]);

      // A challenge works once.
      final (again, _) = await post('/api/signin/passkey', {
        'challenge': options['challenge'],
        'credential': auth.get(options),
      });
      expect(again, 400);
    },
  );

  test(
    'passkeys from another site or with a bad signature are refused',
    () async {
      final me = await claim('bob');
      final (auth, _) = await addPasskey(me);

      var (_, options) = await post('/api/signin/options', {});
      var (code, _) = await post('/api/signin/passkey', {
        'challenge': options['challenge'],
        'credential': auth.get(options, o: 'https://evil.example'),
      });
      expect(code, 400);

      (_, options) = await post('/api/signin/options', {});
      final cred = auth.get(options);
      final r = cred['response'] as Map;
      final sig = unb64u(r['signature'] as String);
      sig[sig.length - 1] ^= 1;
      r['signature'] = b64u(sig);
      (code, _) = await post('/api/signin/passkey', {
        'challenge': options['challenge'],
        'credential': cred,
      });
      expect(code, 400);

      // A passkey made for a different domain.
      final other = FakeAuthenticator(rp: 'evil.example');
      final (_, regOptions) = await post('/api/account/passkey/options', me);
      (code, _) = await post('/api/account/passkey', {
        ...me,
        'challenge': regOptions['challenge'],
        'credential': other.create(regOptions),
      });
      expect(code, 400);
    },
  );

  test('a configured passkey domain refuses other origins', () async {
    handler = buildHandler(lobby, accounts: const AccountConfig(rpId: rpId));
    final (code, _) = await post(
      '/api/signin/options',
      {},
      from: 'https://elsewhere.example',
    );
    expect(code, 400);
    final (ok, body) = await post('/api/signin/options', {});
    expect(ok, 200);
    expect((body['publicKey'] as Map)['rpId'], rpId);
  });

  test('a recovery code signs in once and is replaced', () async {
    final me = await claim('carol');
    final (_, code1) = await addPasskey(me);
    var (status, body) = await post('/api/signin/recovery', {
      'name': 'Carol',
      'code': code1.toLowerCase().replaceAll('-', ' '),
    });
    expect(status, 200);
    expect(body['name'], 'carol');
    final code2 = body['recoveryCode'] as String;
    expect(code2, isNot(code1));
    (status, body) = await post('/api/signin/recovery', {
      'name': 'carol',
      'code': code1,
    });
    expect(status, 403);
  });

  test('linking a device needs the old device to approve', () async {
    final me = await claim('dave');
    final (_, start) = await post('/api/link/start', me);
    final code = start['code'] as String;
    expect(code, matches(RegExp(r'^[A-Z0-9]{4}-[A-Z0-9]{4}$')));

    final (_, redeem) = await post('/api/link/redeem', {
      'code': code.toLowerCase(),
      'label': 'Laptop',
    });
    expect(redeem['name'], 'dave');
    final request = redeem['request'];
    var (_, claimed) = await post('/api/link/claim', {'request': request});
    expect(claimed['state'], 'pending');

    final (_, status) = await post('/api/link/status', {...me, 'code': code});
    expect(status, {'state': 'pending', 'label': 'Laptop'});

    // A second redeem of the same code fails.
    final (dup, _) = await post('/api/link/redeem', {'code': code});
    expect(dup, 400);

    await post('/api/link/approve', {...me, 'code': code, 'approve': true});
    (_, claimed) = await post('/api/link/claim', {'request': request});
    expect(claimed['state'], 'approved');
    expect(claimed['name'], 'dave');
    expect(lobby.store.verify('dave', claimed['token'] as String), isNotNull);
  });

  test(
    'email sign-in links work once and never reveal whether an address is known',
    () async {
      final me = await claim('erin');
      await addPasskey(me);
      final (set, _) = await post('/api/account/email', {
        ...me,
        'email': 'Erin@Example.com',
      });
      expect(set, 200);
      // Only a keyed hash is stored, never the address.
      expect(jsonEncode(lobby.store.toJson()), isNot(contains('xample')));

      var (code, body) = await post('/api/signin/email', {
        'email': 'nobody@example.com',
      });
      expect(code, 200);
      expect(body, {'ok': true});
      expect(sent, isEmpty);

      (code, body) = await post('/api/signin/email', {
        'email': ' erin@example.com',
      });
      expect(code, 200);
      expect(body, {'ok': true});
      expect(sent.single.$1, 'erin@example.com');
      final ticket = RegExp(
        r'signin=([A-Za-z0-9_\-=]+)',
      ).firstMatch(sent.single.$2)!.group(1)!;
      (code, body) = await post('/api/signin/ticket', {
        'ticket': Uri.decodeComponent(ticket),
      });
      expect(code, 200, reason: '$body');
      expect(body['name'], 'erin');
      (code, _) = await post('/api/signin/ticket', {
        'ticket': Uri.decodeComponent(ticket),
      });
      expect(code, 400);
    },
  );

  test('email is off without SMTP and an app address', () async {
    handler = buildHandler(lobby);
    final res = await handler(
      shelf.Request('GET', Uri.parse('http://localhost/api/account/config')),
    );
    expect(jsonDecode(await res.readAsString()), {
      'passkeys': true,
      'email': false,
    });
  });

  test('profiles are private until switched on', () async {
    final me = await claim('frank');
    Future<Map> profile() async {
      final res = await handler(
        shelf.Request('GET', Uri.parse('http://localhost/api/players/frank')),
      );
      return jsonDecode(await res.readAsString()) as Map;
    }

    expect(await profile(), {'name': 'frank', 'private': true});
    await addPasskey(me);
    expect((await profile())['private'], true);
    await post('/api/account/profile', {...me, 'public': true});
    lobby.store.addHistory('hearts', 'frank', 1012);
    final p = await profile();
    expect(p['private'], false);
    expect((p['history'] as Map)['hearts'], hasLength(1));
  });

  test('friends are mutual and need accounts', () async {
    final a = await claim('gina');
    final b = await claim('hank');
    var (code, _) = await post('/api/friends/add', {...a, 'friend': 'hank'});
    expect(code, 403); // gina has no account yet
    await addPasskey(a);
    (code, _) = await post('/api/friends/add', {...a, 'friend': 'hank'});
    expect(code, 404); // hank has no account yet
    await addPasskey(b);
    await post('/api/friends/add', {...a, 'friend': 'Hank'});
    var (_, sb) = await post('/api/account', b);
    expect(sb['requests'], ['gina']);
    await post('/api/friends/add', {...b, 'friend': 'gina'});
    final (_, sa) = await post('/api/account', a);
    expect((sa['friends'] as List).single, {
      'name': 'hank',
      'mutual': true,
      'online': false,
    });
    await post('/api/friends/remove', {...b, 'friend': 'gina'});
    (_, sb) = await post('/api/account', b);
    expect(sb['friends'], isEmpty);
    expect(sb['requests'], isEmpty);
  });

  test('export lists what is stored and delete removes all of it', () async {
    final me = await claim('ivy');
    await addPasskey(me);
    lobby.store.skill('hearts', 'ivy').games = 3;
    lobby.store.addHighScore('klondike-1', 'ivy', 900);
    final (_, data) = await post('/api/account/export', me);
    expect(data['name'], 'ivy');
    expect((data['highScores'] as Map)['klondike-1'], hasLength(1));
    expect(jsonEncode(data), isNot(contains('tokenHash')));
    expect(jsonEncode(data), isNot(contains('recoveryHash')));

    final (code, _) = await post('/api/account/delete', me);
    expect(code, 200);
    expect(lobby.store.isTaken('ivy'), false);
    expect(lobby.store.existingSkill('hearts', 'ivy'), isNull);
    expect(lobby.store.highScores['klondike-1'], isEmpty);
    final (after, _) = await post('/api/account', me);
    expect(after, 403);
  });

  test('stores from before devices keep working', () {
    final r = PlayerRecord.fromJson({
      'name': 'old',
      'tokenHash': Store.hashToken('secret'),
      'created': '2026-12-01T00:00:00.000',
    });
    final s = Store()..players['old'] = r;
    expect(s.verify('old', 'secret'), isNotNull);
    expect(s.verify('old', 'nope'), isNull);
    expect(r.toJson()['devices'], hasLength(1));
  });

  test('signing out one device leaves the others signed in', () async {
    final me = await claim('jack');
    final (_, start) = await post('/api/link/start', me);
    final (_, redeem) = await post('/api/link/redeem', {
      'code': start['code'],
      'label': 'Tablet',
    });
    await post('/api/link/approve', {
      ...me,
      'code': start['code'],
      'approve': true,
    });
    final (_, claimed) = await post('/api/link/claim', {
      'request': redeem['request'],
    });
    final (_, s) = await post('/api/account', me);
    final tablet =
        (s['devices'] as List).firstWhere(
              (d) => (d as Map)['label'] == 'Tablet',
            )
            as Map;
    await post('/api/account/device/remove', {...me, 'id': tablet['id']});
    expect(lobby.store.verify('jack', claimed['token'] as String), isNull);
    expect(lobby.store.verify('jack', me['token'] as String), isNotNull);
  });
}
