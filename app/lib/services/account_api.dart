import 'dart:convert';

import 'package:http/http.dart' as http;

import 'passkeys.dart';
import 'profile.dart';
import 'server.dart';

/// A failed account request, with a message fit to show the player.
class AccountError implements Exception {
  final String message;
  AccountError(this.message);
  @override
  String toString() => message;
}

/// Calls to the server's optional-account API.
///
/// Accounts are optional: nothing here is needed to play. They add passkey
/// sign-in, device linking, recovery, a profile and friends, and store no
/// personal details. See PRIVACY.md.
class AccountApi {
  static Map<String, Object?> get _me => {
    'name': profile.name,
    'token': profile.token,
  };

  static Future<Map<String, dynamic>> _post(
    String path, [
    Map<String, Object?> body = const {},
  ]) async {
    final http.Response res;
    try {
      res = await http.post(
        ServerConfig.api(path),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(body),
      );
    } catch (_) {
      throw AccountError("Couldn't reach the Folding Table server.");
    }
    Map<String, dynamic> j;
    try {
      j = (jsonDecode(res.body) as Map).cast();
    } catch (_) {
      throw AccountError(
        'The Folding Table server had a problem (HTTP ${res.statusCode}).',
      );
    }
    if (res.statusCode != 200) {
      throw AccountError(j['error'] as String? ?? 'Something went wrong.');
    }
    return j;
  }

  static Future<Map<String, dynamic>> _authed(
    String path, [
    Map<String, Object?> body = const {},
  ]) => _post(path, {..._me, ...body});

  static Future<bool> emailEnabled() async {
    try {
      final res = await http.get(ServerConfig.api('account/config'));
      return (jsonDecode(res.body) as Map)['email'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Everything about the signed-in name: devices, passkeys, friends...
  static Future<Map<String, dynamic>> summary() async {
    final s = await _authed('account');
    await profile.setAccount(s['account'] == true);
    return s;
  }

  static String _passkeyError(String name) => switch (name) {
    'NotAllowedError' => 'The passkey prompt was closed or timed out.',
    'InvalidStateError' => 'That passkey is already saved for this account.',
    'NotSupportedError' => 'This browser or device doesn\'t support passkeys.',
    'SecurityError' =>
      'Passkeys only work on the official Folding Table site over HTTPS.',
    _ => 'The passkey didn\'t work ($name).',
  };

  /// Makes a passkey for the signed-in name, turning it into an account the
  /// first time. Returns the new recovery code when one was made.
  static Future<String?> addPasskey() async {
    final options = await _authed('account/passkey/options');
    final cred = jsonDecode(
      await Passkeys.create(jsonEncode(options['publicKey'])),
    ) as Map<String, dynamic>;
    if (cred['error'] != null) {
      throw AccountError(_passkeyError(cred['error'] as String));
    }
    final res = await _authed('account/passkey', {
      'challenge': options['challenge'],
      'credential': cred,
      'label': Passkeys.deviceLabel,
    });
    await profile.setAccount(true);
    return res['recoveryCode'] as String?;
  }

  static Future<void> signInWithPasskey() async {
    final options = await _post('signin/options');
    final cred = jsonDecode(
      await Passkeys.get(jsonEncode(options['publicKey'])),
    ) as Map<String, dynamic>;
    if (cred['error'] != null) {
      throw AccountError(_passkeyError(cred['error'] as String));
    }
    final res = await _post('signin/passkey', {
      'challenge': options['challenge'],
      'credential': cred,
      'label': Passkeys.deviceLabel,
    });
    await profile.signedIn(
      res['name'] as String,
      res['token'] as String,
      isAccount: true,
    );
  }

  /// Signs in with a recovery code and returns the replacement code.
  static Future<String> signInWithRecovery(String name, String code) async {
    final res = await _post('signin/recovery', {
      'name': name.trim(),
      'code': code,
      'label': Passkeys.deviceLabel,
    });
    await profile.signedIn(
      res['name'] as String,
      res['token'] as String,
      isAccount: true,
    );
    return res['recoveryCode'] as String;
  }

  static Future<void> emailSignInLink(String email) =>
      _post('signin/email', {'email': email});

  static Future<void> signInWithTicket(String ticket) async {
    final res = await _post('signin/ticket', {
      'ticket': ticket,
      'label': Passkeys.deviceLabel,
    });
    await profile.signedIn(
      res['name'] as String,
      res['token'] as String,
      isAccount: true,
    );
  }

  static Future<String> newRecoveryCode() async =>
      (await _authed('account/recovery'))['recoveryCode'] as String;

  static Future<Map<String, dynamic>> setEmail(String? email) =>
      _authed('account/email', {'email': email ?? ''});

  static Future<Map<String, dynamic>> setPublicProfile(bool public) =>
      _authed('account/profile', {'public': public});

  static Future<Map<String, dynamic>> removePasskey(String id) =>
      _authed('account/passkey/remove', {'id': id});

  static Future<Map<String, dynamic>> removeDevice(String id) =>
      _authed('account/device/remove', {'id': id});

  static Future<Map<String, dynamic>> addFriend(String name) =>
      _authed('friends/add', {'friend': name.trim()});

  static Future<Map<String, dynamic>> removeFriend(String name) =>
      _authed('friends/remove', {'friend': name});

  static Future<String> export() async =>
      const JsonEncoder.withIndent('  ')
          .convert(await _authed('account/export'));

  /// Deletes the name, account, ratings and everything else, then forgets
  /// it on this device.
  static Future<void> delete() async {
    await _authed('account/delete');
    await profile.signOut();
  }

  // ---- Linking a device ----

  /// On the signed-in device: a one-time code for the new device.
  static Future<String> linkStart() async =>
      (await _authed('link/start'))['code'] as String;

  /// On the signed-in device: `waiting`, `pending` (with `label`),
  /// `approved`, `denied` or `expired`.
  static Future<Map<String, dynamic>> linkStatus(String code) =>
      _authed('link/status', {'code': code});

  static Future<void> linkApprove(String code, bool approve) =>
      _authed('link/approve', {'code': code, 'approve': approve});

  /// On the new device: sends the code; returns the request id and the
  /// name it belongs to.
  static Future<(String, String)> linkRedeem(String code) async {
    final res = await _post('link/redeem', {
      'code': code,
      'label': Passkeys.deviceLabel,
    });
    return (res['request'] as String, res['name'] as String? ?? '');
  }

  /// On the new device: true once approved (and signed in), false while
  /// waiting. Throws when turned down or expired.
  static Future<bool> linkClaim(String request) async {
    final res = await _post('link/claim', {'request': request});
    switch (res['state']) {
      case 'approved':
        await profile.signedIn(res['name'] as String, res['token'] as String);
        await summary().catchError((_) => <String, dynamic>{});
        return true;
      case 'denied':
        throw AccountError('The other device said no.');
      case 'expired':
        throw AccountError('The code expired. Make a new one and try again.');
    }
    return false;
  }
}
