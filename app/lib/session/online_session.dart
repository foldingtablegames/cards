import 'dart:async';
import 'dart:convert';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../services/profile.dart';
import '../services/server.dart';
import 'game_session.dart';

class RoomSeat {
  final String? name;
  final bool bot;
  final bool named;
  final bool away;
  RoomSeat(this.name, this.bot, this.named, this.away);
}

class RoomState {
  final String code;
  final String game;
  final bool rated;
  final bool started;
  final bool finished;
  final bool host;
  final int? you;
  final List<RoomSeat> seats;

  /// House rules the host picked, if any.
  final Map<String, Object?>? options;

  RoomState.fromJson(Map<String, dynamic> j)
    : code = j['code'] as String,
      game = j['game'] as String,
      rated = j['rated'] as bool,
      started = j['started'] as bool,
      finished = j['finished'] as bool,
      host = j['host'] as bool,
      you = j['you'] as int?,
      options = (j['options'] as Map?)?.cast<String, Object?>(),
      seats = [
        for (final s in j['seats'] as List)
          RoomSeat(
            s['name'] as String?,
            s['bot'] as bool,
            s['named'] as bool,
            s['away'] as bool,
          ),
      ];
}

/// A connection to the Folding Table server: hosting or joining a table by
/// code, quick matches, and the game itself.
class OnlineSession extends GameSession {
  WebSocketChannel? _ws;
  StreamSubscription? _sub;
  RoomState? room;
  TableView? _view;
  String? _error;
  bool connected = false;
  bool queued = false;

  /// A short confirmation to show in the waiting room, such as an invite sent.
  String? notice;
  int queueWaiting = 0;
  final List<String> _notes = [];
  bool _disposed = false;

  /// What to do once connected (create, join or queue), replayed on reconnect.
  final Map<String, Object?> _intent;

  OnlineSession._(this._intent) {
    _connect();
  }

  factory OnlineSession.host(
    String game,
    int players, {
    bool rated = false,
    Map<String, Object?>? options,
  }) => OnlineSession._({
    't': 'create',
    'game': game,
    'players': players,
    'rated': rated,
    'options': ?options,
  });

  factory OnlineSession.join(String code) =>
      OnlineSession._({'t': 'join', 'code': code.trim().toUpperCase()});

  factory OnlineSession.quickMatch(String game, int players) =>
      OnlineSession._({'t': 'queue', 'game': game, 'players': players});

  @override
  TableView? get view => _view;
  @override
  String? get error => _error;
  @override
  List<String> get resultNotes => _notes;

  void _connect() {
    try {
      _ws = WebSocketChannel.connect(ServerConfig.ws);
    } catch (_) {
      _fail();
      return;
    }
    _sub = _ws!.stream.listen(
      (data) => _onMessage(jsonDecode(data as String) as Map<String, dynamic>),
      onDone: _onClosed,
      onError: (_) => _onClosed(),
    );
    _send({
      't': 'hello',
      'clientId': profile.clientId,
      if (profile.name != null) 'name': profile.name,
      if (profile.token != null) 'token': profile.token,
    });
  }

  void _fail() {
    _error = "Couldn't reach the Folding Table server.";
    _changed();
  }

  void _onClosed() {
    connected = false;
    if (_disposed) return;
    _error = 'Connection lost. Reconnecting…';
    _changed();
    Future.delayed(const Duration(seconds: 2), () {
      if (!_disposed) _connect();
    });
  }

  void _send(Map<String, Object?> m) => _ws?.sink.add(jsonEncode(m));

  void _onMessage(Map<String, dynamic> m) {
    switch (m['t']) {
      case 'welcome':
        connected = true;
        _error = null;
        // A fresh connection: (re)do what we came for, unless the server
        // already put us back in our seat.
        Future.delayed(const Duration(milliseconds: 50), () {
          if (room == null || room!.finished) _send(_intent);
        });
      case 'room':
        room = RoomState.fromJson(m);
        queued = false;
        // Once in a room, reconnecting should rejoin it rather than start anew.
        _intent
          ..clear()
          ..addAll({'t': 'join', 'code': room!.code});
      case 'view':
        _view = TableView.fromJson((m['view'] as Map).cast<String, Object?>());
      case 'queued':
        queued = true;
        queueWaiting = m['waiting'] as int;
      case 'unqueued':
        queued = false;
      case 'result':
        _notes.clear();
        for (final c in m['changes'] as List) {
          final d = (c['after'] as int) - (c['before'] as int);
          _notes.add('${c['name']}: ${c['after']} (${d >= 0 ? '+' : ''}$d)');
        }
      case 'invited':
        notice = 'Invite sent to ${m['to']}.';
      case 'error':
        _error = m['message'] as String;
    }
    _changed();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void start() => _send({'t': 'start'});

  /// Sends a friend this table's code (account holders, mutual friends).
  void invite(String friend) {
    _error = null;
    _send({'t': 'invite', 'to': friend});
  }

  @override
  void play(String moveId) {
    _error = null;
    _send({'t': 'move', 'id': moveId});
  }

  @override
  void dispose() {
    _disposed = true;
    _send({'t': room != null ? 'leave' : 'unqueue'});
    _sub?.cancel();
    _ws?.sink.close();
    super.dispose();
  }
}
