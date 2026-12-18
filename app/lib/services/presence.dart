import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'profile.dart';
import 'server.dart';

/// A table invite from a friend.
class Invite {
  final String from;
  final String code;
  final String game;
  Invite(this.from, this.code, this.game);
}

/// Keeps account holders reachable for friends' table invites while the app
/// is open, and shows them as online to their friends. Only connects for
/// accounts; guests and plain names never open this connection.
class Presence {
  WebSocketChannel? _ws;
  StreamSubscription? _sub;
  Timer? _retry;
  int _backoff = 2;
  String? _for;

  /// Invites as they arrive.
  final invites = StreamController<Invite>.broadcast();

  void start() {
    profile.addListener(_sync);
    _sync();
  }

  void _sync() {
    final want =
        profile.named && profile.account && ServerConfig.onlineAvailable
        ? '${profile.name}:${profile.token}'
        : null;
    if (want == _for) return;
    _close();
    _for = want;
    if (want != null) _connect();
  }

  void _connect() {
    try {
      _ws = WebSocketChannel.connect(ServerConfig.ws);
    } catch (_) {
      _scheduleRetry();
      return;
    }
    _sub = _ws!.stream.listen(
      (data) {
        final m = jsonDecode(data as String) as Map<String, dynamic>;
        if (m['t'] == 'welcome') _backoff = 2;
        if (m['t'] == 'invite') {
          invites.add(
            Invite(
              m['from'] as String,
              m['code'] as String,
              m['game'] as String,
            ),
          );
        }
      },
      onDone: _scheduleRetry,
      onError: (_) => _scheduleRetry(),
    );
    _ws!.sink.add(
      jsonEncode({
        't': 'hello',
        'clientId': '${profile.clientId}-presence',
        'name': profile.name,
        'token': profile.token,
      }),
    );
  }

  void _scheduleRetry() {
    if (_for == null) return;
    _retry?.cancel();
    _retry = Timer(Duration(seconds: _backoff), () {
      if (_for != null) _connect();
    });
    _backoff = (_backoff * 2).clamp(2, 60);
  }

  void _close() {
    _retry?.cancel();
    _sub?.cancel();
    _ws?.sink.close();
    _ws = null;
  }

  @visibleForTesting
  void stop() {
    profile.removeListener(_sync);
    _for = null;
    _close();
  }
}

final presence = Presence();
