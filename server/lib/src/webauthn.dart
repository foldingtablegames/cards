import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart' as pc;

/// Passkey (WebAuthn) checks for the server side.
///
/// Only what passkeys need: registration with `attestation: "none"` (we never
/// ask who made the authenticator, so nothing about the device is recorded),
/// and sign-in assertions signed with ES256 (ECDSA P-256, what every passkey
/// provider uses) or RS256 (some Windows Hello keys). Signatures are checked
/// with PointyCastle.

/// COSE algorithm ids we accept, in order of preference.
const coseES256 = -7;
const coseRS256 = -257;

class WebAuthnError implements Exception {
  final String message;
  WebAuthnError(this.message);
  @override
  String toString() => 'WebAuthnError: $message';
}

// ------------------------------------------------------------------ base64url

String b64u(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

Uint8List unb64u(String s) {
  var t = s.replaceAll('-', '+').replaceAll('_', '/');
  t = t.padRight((t.length + 3) ~/ 4 * 4, '=');
  try {
    return base64.decode(t);
  } on FormatException {
    throw WebAuthnError('Bad base64url');
  }
}

// ----------------------------------------------------------------------- CBOR

/// A small CBOR (RFC 8949) reader: enough for attestation objects and COSE
/// keys. Rejects indefinite lengths and anything deeper than 8 levels.
class Cbor {
  final Uint8List _b;
  int offset;
  Cbor(this._b, [this.offset = 0]);

  static Object? decode(Uint8List bytes) {
    final c = Cbor(bytes);
    final v = c.read();
    if (c.offset != bytes.length) throw WebAuthnError('Trailing CBOR data');
    return v;
  }

  int _byte() {
    if (offset >= _b.length) throw WebAuthnError('Truncated CBOR');
    return _b[offset++];
  }

  int _arg(int info) {
    if (info < 24) return info;
    final n = switch (info) {
      24 => 1,
      25 => 2,
      26 => 4,
      27 => 8,
      _ => throw WebAuthnError('Unsupported CBOR length'),
    };
    var v = 0;
    for (var i = 0; i < n; i++) {
      v = (v << 8) | _byte();
    }
    if (v < 0) throw WebAuthnError('CBOR length too large');
    return v;
  }

  Uint8List _take(int n) {
    if (n < 0 || offset + n > _b.length) throw WebAuthnError('Truncated CBOR');
    final r = Uint8List.sublistView(_b, offset, offset + n);
    offset += n;
    return r;
  }

  Object? read([int depth = 0]) {
    if (depth > 8) throw WebAuthnError('CBOR nested too deeply');
    final ib = _byte();
    final major = ib >> 5, info = ib & 31;
    switch (major) {
      case 0:
        return _arg(info);
      case 1:
        return -1 - _arg(info);
      case 2:
        return Uint8List.fromList(_take(_arg(info)));
      case 3:
        return utf8.decode(_take(_arg(info)));
      case 4:
        final n = _arg(info);
        if (n > 1024) throw WebAuthnError('CBOR array too long');
        return [for (var i = 0; i < n; i++) read(depth + 1)];
      case 5:
        final n = _arg(info);
        if (n > 1024) throw WebAuthnError('CBOR map too long');
        final m = <Object?, Object?>{};
        for (var i = 0; i < n; i++) {
          final k = read(depth + 1);
          m[k] = read(depth + 1);
        }
        return m;
      case 6:
        _arg(info); // Tag number: ignored, read the tagged item.
        return read(depth + 1);
      case 7:
        return switch (info) {
          20 => false,
          21 => true,
          22 => null,
          _ => throw WebAuthnError('Unsupported CBOR simple value'),
        };
    }
    throw WebAuthnError('Bad CBOR');
  }
}

/// Encodes ints, strings, byte lists, lists and maps as CBOR. Used to store
/// public keys and by tests that play the part of an authenticator.
Uint8List cborEncode(Object? v) {
  final out = BytesBuilder();
  void head(int major, int n) {
    if (n < 24) {
      out.addByte(major << 5 | n);
    } else if (n < 0x100) {
      out
        ..addByte(major << 5 | 24)
        ..addByte(n);
    } else if (n < 0x10000) {
      out
        ..addByte(major << 5 | 25)
        ..add([n >> 8, n & 0xff]);
    } else {
      out
        ..addByte(major << 5 | 26)
        ..add([n >> 24 & 0xff, n >> 16 & 0xff, n >> 8 & 0xff, n & 0xff]);
    }
  }

  void write(Object? v) {
    switch (v) {
      case int i when i >= 0:
        head(0, i);
      case int i:
        head(1, -1 - i);
      case Uint8List b:
        head(2, b.length);
        out.add(b);
      case String s:
        final b = utf8.encode(s);
        head(3, b.length);
        out.add(b);
      case List l:
        head(4, l.length);
        l.forEach(write);
      case Map m:
        head(5, m.length);
        m.forEach((k, v) {
          write(k);
          write(v);
        });
      case bool b:
        out.addByte(b ? 0xf5 : 0xf4);
      case null:
        out.addByte(0xf6);
      default:
        throw ArgumentError('Cannot CBOR-encode $v');
    }
  }

  write(v);
  return out.toBytes();
}

// --------------------------------------------------------- authenticator data

class AuthData {
  final Uint8List raw;
  final Uint8List rpIdHash;
  final int flags;
  final int signCount;
  final Uint8List? credentialId;
  final Uint8List? publicKey; // COSE_Key, CBOR-encoded.

  AuthData._(
    this.raw,
    this.rpIdHash,
    this.flags,
    this.signCount,
    this.credentialId,
    this.publicKey,
  );

  bool get userPresent => flags & 0x01 != 0;
  bool get userVerified => flags & 0x04 != 0;

  factory AuthData.parse(Uint8List b) {
    if (b.length < 37) throw WebAuthnError('Authenticator data too short');
    final flags = b[32];
    final count = ByteData.sublistView(b, 33, 37).getUint32(0);
    Uint8List? credId, key;
    if (flags & 0x40 != 0) {
      if (b.length < 55) throw WebAuthnError('Credential data missing');
      final len = b[53] << 8 | b[54];
      final start = 55;
      if (start + len > b.length) throw WebAuthnError('Credential id cut off');
      credId = Uint8List.fromList(b.sublist(start, start + len));
      final c = Cbor(b, start + len);
      c.read();
      key = Uint8List.fromList(b.sublist(start + len, c.offset));
    }
    return AuthData._(
      b,
      Uint8List.fromList(b.sublist(0, 32)),
      flags,
      count,
      credId,
      key,
    );
  }
}

// ------------------------------------------------------------------ COSE keys

/// A public key from a COSE_Key map, checked and ready to verify signatures.
class CoseKey {
  final int alg;
  final Map<Object?, Object?> _m;
  CoseKey._(this.alg, this._m);

  factory CoseKey.parse(Uint8List cbor) {
    final m = Cbor.decode(cbor);
    if (m is! Map) throw WebAuthnError('Public key is not a COSE map');
    final kty = m[1], alg = m[3];
    if (kty == 2 && alg == coseES256) {
      final x = m[-2], y = m[-3];
      if (m[-1] != 1 || x is! Uint8List || y is! Uint8List) {
        throw WebAuthnError('Unsupported EC key');
      }
      if (x.length != 32 || y.length != 32) throw WebAuthnError('Bad EC key');
      return CoseKey._(coseES256, m);
    }
    if (kty == 3 && alg == coseRS256) {
      if (m[-1] is! Uint8List || m[-2] is! Uint8List) {
        throw WebAuthnError('Bad RSA key');
      }
      return CoseKey._(coseRS256, m);
    }
    throw WebAuthnError('Unsupported key type (alg $alg)');
  }

  bool verify(Uint8List message, Uint8List signature) {
    try {
      if (alg == coseES256) {
        final domain = pc.ECCurve_secp256r1();
        final point = domain.curve.createPoint(
          _int(_m[-2] as Uint8List),
          _int(_m[-3] as Uint8List),
        );
        final signer = pc.Signer('SHA-256/ECDSA')
          ..init(false, pc.PublicKeyParameter(pc.ECPublicKey(point, domain)));
        final (r, s) = _derSignature(signature);
        return signer.verifySignature(message, pc.ECSignature(r, s));
      }
      final key = pc.RSAPublicKey(
        _int(_m[-1] as Uint8List),
        _int(_m[-2] as Uint8List),
      );
      final signer = pc.RSASigner(pc.SHA256Digest(), '0609608648016503040201')
        ..init(false, pc.PublicKeyParameter<pc.RSAPublicKey>(key));
      return signer.verifySignature(message, pc.RSASignature(signature));
    } on WebAuthnError {
      return false;
    } on ArgumentError {
      return false;
    } on StateError {
      return false;
    }
  }
}

BigInt _int(Uint8List b) {
  var r = BigInt.zero;
  for (final x in b) {
    r = (r << 8) | BigInt.from(x);
  }
  return r;
}

/// ECDSA signatures from authenticators are ASN.1 DER: SEQUENCE { r, s }.
(BigInt, BigInt) _derSignature(Uint8List d) {
  var i = 0;
  int next() {
    if (i >= d.length) throw WebAuthnError('Bad signature');
    return d[i++];
  }

  int len() {
    var n = next();
    if (n < 0x80) return n;
    final k = n & 0x7f;
    if (k > 2) throw WebAuthnError('Bad signature');
    n = 0;
    for (var j = 0; j < k; j++) {
      n = n << 8 | next();
    }
    return n;
  }

  BigInt integer() {
    if (next() != 0x02) throw WebAuthnError('Bad signature');
    final n = len();
    if (n == 0 || i + n > d.length) throw WebAuthnError('Bad signature');
    final v = _int(Uint8List.sublistView(d, i, i + n));
    i += n;
    return v;
  }

  if (next() != 0x30) throw WebAuthnError('Bad signature');
  len();
  final r = integer(), s = integer();
  if (i != d.length) throw WebAuthnError('Bad signature');
  return (r, s);
}

// ------------------------------------------------------------- the ceremonies

/// A passkey saved for an account.
class NewCredential {
  final String id; // base64url credential id
  final Uint8List publicKey; // COSE_Key
  final int alg;
  final int signCount;
  NewCredential(this.id, this.publicKey, this.alg, this.signCount);
}

Map<String, Object?> _clientData(
  Object? response,
  String type,
  String challenge,
  String origin,
) {
  if (response is! Map) throw WebAuthnError('Missing response');
  final raw = unb64u(response['clientDataJSON'] as String? ?? '');
  final Map<String, Object?> cd;
  try {
    cd = (jsonDecode(utf8.decode(raw)) as Map).cast();
  } on FormatException {
    throw WebAuthnError('Bad client data');
  }
  if (cd['type'] != type) throw WebAuthnError('Wrong ceremony type');
  if (cd['challenge'] != challenge) throw WebAuthnError('Challenge mismatch');
  if (cd['origin'] != origin) throw WebAuthnError('Origin mismatch');
  return cd;
}

void _checkRp(AuthData a, String rpId) {
  final want = sha256.convert(utf8.encode(rpId)).bytes;
  for (var i = 0; i < 32; i++) {
    if (a.rpIdHash[i] != want[i]) throw WebAuthnError('Wrong relying party');
  }
  if (!a.userPresent) throw WebAuthnError('User not present');
}

/// Checks the browser's answer to `navigator.credentials.create()`.
NewCredential verifyRegistration(
  Map<String, Object?> credential, {
  required String challenge,
  required String origin,
  required String rpId,
}) {
  final response = credential['response'];
  _clientData(response, 'webauthn.create', challenge, origin);
  final att = Cbor.decode(
    unb64u((response as Map)['attestationObject'] as String? ?? ''),
  );
  if (att is! Map || att['authData'] is! Uint8List) {
    throw WebAuthnError('Bad attestation object');
  }
  final auth = AuthData.parse(att['authData'] as Uint8List);
  _checkRp(auth, rpId);
  final id = auth.credentialId, key = auth.publicKey;
  if (id == null || key == null) throw WebAuthnError('No credential');
  if (credential['id'] != b64u(id)) {
    throw WebAuthnError('Credential id mismatch');
  }
  final cose = CoseKey.parse(key);
  return NewCredential(b64u(id), key, cose.alg, auth.signCount);
}

/// Checks the browser's answer to `navigator.credentials.get()` against the
/// stored [publicKey]. Returns the authenticator's new signature counter.
int verifyAssertion(
  Map<String, Object?> credential, {
  required String challenge,
  required String origin,
  required String rpId,
  required Uint8List publicKey,
  required int storedSignCount,
}) {
  final response = credential['response'];
  _clientData(response, 'webauthn.get', challenge, origin);
  final r = response as Map;
  final authRaw = unb64u(r['authenticatorData'] as String? ?? '');
  final auth = AuthData.parse(authRaw);
  _checkRp(auth, rpId);
  final clientHash = sha256
      .convert(unb64u(r['clientDataJSON'] as String))
      .bytes;
  final signed = Uint8List.fromList([...authRaw, ...clientHash]);
  final sig = unb64u(r['signature'] as String? ?? '');
  if (!CoseKey.parse(publicKey).verify(signed, sig)) {
    throw WebAuthnError('Bad signature');
  }
  // A counter that goes backwards suggests a cloned authenticator. Synced
  // passkeys always report 0, which is fine.
  if (auth.signCount != 0 || storedSignCount != 0) {
    if (auth.signCount <= storedSignCount) {
      throw WebAuthnError('Signature counter went backwards');
    }
  }
  return auth.signCount;
}
