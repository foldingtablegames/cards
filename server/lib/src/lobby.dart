import 'dart:async';
import 'dart:math';

import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';

import 'play_styles.dart';
import 'ratings.dart';
import 'store.dart';

/// Anything that can receive messages: a WebSocket, or a fake in tests.
abstract class Client {
  void send(Map<String, Object?> message);
}

/// One connected player.
class Session {
  final Client client;

  /// Random id the browser keeps, so a player who reloads gets their seat back.
  String clientId;
  String name;

  /// True once the player has proved they own a claimed username.
  bool named = false;
  Room? room;
  bool connected = true;

  Session(this.client, this.clientId, this.name);

  void send(Map<String, Object?> m) {
    if (connected) client.send(m);
  }
}

class Seat {
  Session? player;
  String name;
  bool bot;
  DateTime? disconnectedAt;

  Seat.empty() : name = '', bot = false;

  bool get open => player == null && !bot;
}

/// A table: the lobby before the game, then the game itself.
class Room {
  final String code;
  final GameDefinition def;
  final bool rated;
  final BotLevel botLevel;

  /// House rules the host picked, for games that have them. Rated rooms
  /// always play standard rules.
  final Map<String, Object?>? options;
  final List<Seat> seats;
  final List<Session> spectators = [];
  Session? host;
  CardGame? game;
  bool finished = false;
  Timer? botTimer;

  /// Each computer seat's play style, for games that use them (poker),
  /// fixed when the game starts so a style can't change mid-game.
  SeatStyles? styles;
  DateTime lastActivity = DateTime.now();
  final Random random = Random.secure();

  Room(
    this.code,
    this.def,
    int players, {
    required this.rated,
    required this.botLevel,
    this.options,
  }) : seats = List.generate(players, (_) => Seat.empty());

  bool get started => game != null;

  Iterable<Session> get members => [
    for (final s in seats)
      if (s.player != null) s.player!,
    ...spectators,
  ];

  int? seatOf(Session p) {
    for (var i = 0; i < seats.length; i++) {
      if (seats[i].player == p) return i;
    }
    return null;
  }
}

/// Runs every room, the quick-match queue and rating updates. Transport
/// agnostic: the HTTP layer feeds it messages from WebSockets.
class Lobby {
  final Store store;
  final Ratings ratings;
  final Map<String, Room> rooms = {};
  final List<Session> sessions = [];
  final Duration botDelay;
  final Duration reconnectGrace;

  /// Play styles for computer players in poker games.
  final PlayStyleSource playStyles;
  final Map<String, List<_QueueEntry>> _queue = {};
  final Random _random = Random.secure();
  Timer? _ticker;

  Lobby(
    this.store, {
    this.botDelay = const Duration(milliseconds: 800),
    this.reconnectGrace = const Duration(seconds: 60),
    PlayStyleSource? playStyles,
    bool startTicker = true,
  }) : ratings = Ratings(store),
       playStyles = playStyles ?? PlayStyleSource.builtIn() {
    if (startTicker) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    }
  }

  void close() {
    _ticker?.cancel();
    for (final r in rooms.values) {
      r.botTimer?.cancel();
    }
  }

  // ---- Connections ----

  Session connect(Client client) {
    final s = Session(client, _newId(), 'Guest${1000 + _random.nextInt(9000)}');
    sessions.add(s);
    return s;
  }

  void disconnect(Session s) {
    s.connected = false;
    sessions.remove(s);
    _unqueue(s);
    final room = s.room;
    if (room == null) return;
    final seat = room.seatOf(s);
    if (seat == null) {
      room.spectators.remove(s);
      return;
    }
    if (!room.started) {
      _leaveRoom(s);
    } else {
      room.seats[seat].disconnectedAt = DateTime.now();
      _broadcastRoom(room);
    }
  }

  void handle(Session s, Map<String, Object?> m) {
    try {
      switch (m['t']) {
        case 'hello':
          _hello(s, m);
        case 'create':
          _create(s, m);
        case 'join':
          _join(s, (m['code'] as String).toUpperCase());
        case 'leave':
          _leaveRoom(s);
        case 'start':
          _start(s);
        case 'move':
          _move(s, m['id'] as String);
        case 'queue':
          _enqueue(s, m['game'] as String, m['players'] as int?);
        case 'unqueue':
          _unqueue(s);
          s.send({'t': 'unqueued'});
        case 'invite':
          _invite(s, m['to'] as String? ?? '');
        default:
          throw _Oops('Unknown message "${m['t']}"');
      }
    } on _Oops catch (e) {
      s.send({'t': 'error', 'message': e.message});
    } on IllegalMove catch (e) {
      s.send({'t': 'error', 'message': e.message});
    }
  }

  void _hello(Session s, Map<String, Object?> m) {
    final clientId = m['clientId'] as String?;
    if (clientId != null && clientId.length >= 8) s.clientId = clientId;
    final name = m['name'] as String?, token = m['token'] as String?;
    if (name != null && token != null && store.verify(name, token) != null) {
      s.name = store.players[Store.key(name)]!.name;
      s.named = true;
    } else if (name != null &&
        Store.validateName(name) == null &&
        !store.isTaken(name)) {
      // An unclaimed name can be used as a guest name.
      s.name = name;
    }
    s.send({
      't': 'welcome',
      'clientId': s.clientId,
      'name': s.name,
      'named': s.named,
    });
    // Back from a reload or a dropped connection? Retake the seat.
    for (final room in rooms.values) {
      for (final seat in room.seats) {
        final old = seat.player;
        if (old != null &&
            old != s &&
            !old.connected &&
            old.clientId == s.clientId) {
          seat.player = s;
          seat.disconnectedAt = null;
          s.room = room;
          _broadcastRoom(room);
          _sendView(room, s);
          return;
        }
      }
    }
  }

  // ---- Accounts ----

  /// True if a signed-in player called [name] is connected right now.
  bool isOnline(String name) {
    final k = Store.key(name);
    return sessions.any((s) => s.named && Store.key(s.name) == k);
  }

  /// After a name is deleted, its open connections carry on as guests.
  void forget(String name) {
    final k = Store.key(name);
    for (final s in sessions) {
      if (s.named && Store.key(s.name) == k) {
        s.named = false;
        s.send({
          't': 'welcome',
          'clientId': s.clientId,
          'name': s.name,
          'named': false,
        });
      }
    }
  }

  /// Sends a friend the code of the table [s] is at. Account holders only,
  /// and only between players who added each other as friends.
  void _invite(Session s, String to) {
    final room = s.room;
    if (room == null) throw _Oops('Sit at a table first');
    final mine = s.named ? store.players[Store.key(s.name)]?.account : null;
    final them = store.players[Store.key(to)];
    final theirs = them?.account;
    if (mine == null ||
        theirs == null ||
        !mine.friends.contains(Store.key(to)) ||
        !theirs.friends.contains(Store.key(s.name))) {
      throw _Oops('You can invite friends who added you back');
    }
    var sent = false;
    for (final o in sessions) {
      if (o.named && Store.key(o.name) == Store.key(to)) {
        o.send({
          't': 'invite',
          'from': s.name,
          'code': room.code,
          'game': room.def.info.name,
        });
        sent = true;
      }
    }
    if (!sent) throw _Oops('$to isn\'t online right now');
    s.send({'t': 'invited', 'to': them!.name});
  }

  // ---- Rooms ----

  GameDefinition _def(String id) =>
      gameRegistry[id] ?? (throw _Oops('"$id" can\'t be played online yet'));

  Room _create(Session s, Map<String, Object?> m, {bool rated = false}) {
    final def = _def(m['game'] as String);
    final players = (m['players'] as int?) ?? def.info.defaultPlayers;
    if (players < def.info.minPlayers || players > def.info.maxPlayers) {
      throw _Oops(
        '${def.info.name} is for ${def.info.minPlayers} to ${def.info.maxPlayers} players',
      );
    }
    final isRated = rated || m['rated'] == true;
    final options = isRated || !def.hasOptions
        ? null
        : (m['options'] as Map?)?.cast<String, Object?>();
    if (options != null) {
      // Bad house rules fail here, not when the host presses Start.
      try {
        def.start(List.filled(players, ''), Random(), options: options);
      } catch (_) {
        throw _Oops('Those house rules are not valid');
      }
    }
    _leaveRoom(s);
    final room = Room(
      _newCode(),
      def,
      players,
      rated: isRated,
      botLevel: BotLevel.values.byName((m['botLevel'] as String?) ?? 'normal'),
      options: options,
    );
    rooms[room.code] = room;
    room.host = s;
    _sit(room, s, 0);
    _broadcastRoom(room);
    return room;
  }

  void _sit(Room room, Session s, int seat) {
    room.seats[seat]
      ..player = s
      ..name = s.name
      ..bot = false
      ..disconnectedAt = null;
    s.room = room;
  }

  void _join(Session s, String code) {
    final room = rooms[code] ?? (throw _Oops('No table with code $code'));
    if (s.room == room) return;
    _leaveRoom(s);
    room.lastActivity = DateTime.now();
    final open = room.seats.indexWhere((x) => x.open);
    if (!room.started && open >= 0) {
      _sit(room, s, open);
    } else {
      room.spectators.add(s);
      s.room = room;
    }
    _broadcastRoom(room);
    if (room.started) _sendView(room, s);
  }

  void _leaveRoom(Session s) {
    final room = s.room;
    if (room == null) return;
    s.room = null;
    room.spectators.remove(s);
    final seat = room.seatOf(s);
    if (seat != null) {
      if (room.started && !room.finished) {
        // A player who walks out of a game is replaced by a computer player.
        room.seats[seat]
          ..player = null
          ..bot = true
          ..name = '${room.seats[seat].name} (bot)';
      } else {
        room.seats[seat] = Seat.empty();
      }
    }
    if (room.host == s) {
      room.host = room.seats
          .map((x) => x.player)
          .whereType<Session>()
          .firstOrNull;
    }
    if (room.members.isEmpty) {
      room.botTimer?.cancel();
      rooms.remove(room.code);
      return;
    }
    _broadcastRoom(room);
    _scheduleBots(room);
  }

  void _start(Session s) {
    final room = s.room ?? (throw _Oops('You are not at a table'));
    if (room.host != s) throw _Oops('Only the host can start the game');
    if (room.started) throw _Oops('The game has already started');
    _begin(room);
  }

  void _begin(Room room) {
    for (var i = 0; i < room.seats.length; i++) {
      final seat = room.seats[i];
      if (seat.open) {
        seat
          ..bot = true
          ..name = 'Bot ${i + 1}';
      }
    }
    room.game = room.def.start(
      [for (final x in room.seats) x.name],
      room.random,
      options: room.options,
    );
    if (room.def.usesPlayStyles) room.styles = SeatStyles(playStyles.book);
    room.lastActivity = DateTime.now();
    _broadcastRoom(room);
    _broadcastViews(room);
    _scheduleBots(room);
  }

  void _move(Session s, String id) {
    final room = s.room ?? (throw _Oops('You are not at a table'));
    final game = room.game ?? (throw _Oops('The game has not started'));
    final seat = room.seatOf(s) ?? (throw _Oops('You are watching this table'));
    game.play(seat, id);
    _afterMove(room);
  }

  void _afterMove(Room room) {
    room.lastActivity = DateTime.now();
    _broadcastViews(room);
    if (room.game!.isOver) {
      _finish(room);
    } else {
      _scheduleBots(room);
    }
  }

  /// Seats a computer plays for: bots, and players gone longer than the grace period.
  bool _botControls(Room room, int seat) {
    final x = room.seats[seat];
    if (x.bot) return true;
    final gone = x.disconnectedAt;
    return gone != null && DateTime.now().difference(gone) >= reconnectGrace;
  }

  void _scheduleBots(Room room) {
    final game = room.game;
    if (game == null || game.isOver || room.botTimer?.isActive == true) return;
    final seat = game.awaiting.where((s) => _botControls(room, s)).firstOrNull;
    if (seat == null) return;
    room.botTimer = Timer(botDelay, () {
      if (!rooms.containsKey(room.code) || game.isOver) return;
      if (!game.awaiting.contains(seat)) return _scheduleBots(room);
      final bot = room.def.botFor(room.botLevel, seat, styles: room.styles);
      game.play(seat, bot.choose(game.view(seat), room.random));
      _afterMove(room);
    });
  }

  void _finish(Room room) {
    if (room.finished) return;
    room.finished = true;
    final game = room.game!;
    var changes = const <RatingChange>[];
    if (room.rated) {
      changes = ratings.record(
        room.def.id,
        [
          for (final x in room.seats)
            x.player != null && x.player!.named ? x.player!.name : null,
        ],
        game.placements,
        teams: game.teams,
      );
    }
    final msg = {
      't': 'result',
      'placements': game.placements,
      'changes': [for (final c in changes) c.toJson()],
    };
    for (final m in room.members) {
      m.send(msg);
    }
  }

  // ---- Quick match ----

  void _enqueue(Session s, String game, int? players) {
    final def = _def(game);
    final n = players ?? def.info.defaultPlayers;
    if (n < def.info.minPlayers || n > def.info.maxPlayers) {
      throw _Oops(
        '${def.info.name} is for ${def.info.minPlayers} to ${def.info.maxPlayers} players',
      );
    }
    _unqueue(s);
    _leaveRoom(s);
    final rating = s.named ? store.skill(game, s.name).display : 1000;
    final key = '$game/$n';
    _queue
        .putIfAbsent(key, () => [])
        .add(_QueueEntry(s, rating, DateTime.now()));
    s.send({
      't': 'queued',
      'game': game,
      'players': n,
      'waiting': _queue[key]!.length,
    });
    _matchQueue(key);
  }

  void _unqueue(Session s) {
    for (final q in _queue.values) {
      q.removeWhere((e) => e.session == s);
    }
  }

  /// Players match when their ratings are close; the window widens the
  /// longer someone waits, so nobody waits forever.
  void _matchQueue(String key) {
    final q = _queue[key];
    if (q == null) return;
    final parts = key.split('/');
    final game = parts[0], n = int.parse(parts[1]);
    final now = DateTime.now();
    int window(_QueueEntry e) => 100 + 25 * now.difference(e.since).inSeconds;
    q.sort((a, b) => a.rating.compareTo(b.rating));
    for (var i = 0; i + n <= q.length; i++) {
      final group = q.sublist(i, i + n);
      final spread = group.last.rating - group.first.rating;
      if (group.every((e) => window(e) >= spread)) {
        q.removeRange(i, i + n);
        final room = _create(group.first.session, {
          'game': game,
          'players': n,
        }, rated: true);
        for (var k = 1; k < n; k++) {
          _sit(room, group[k].session, k);
        }
        _begin(room);
        return _matchQueue(key);
      }
    }
  }

  /// Runs once a second: matchmaking, bots for absent players, cleanup.
  void tick() {
    for (final key in _queue.keys.toList()) {
      _matchQueue(key);
    }
    final now = DateTime.now();
    for (final room in rooms.values.toList()) {
      _scheduleBots(room);
      final idle = now.difference(room.lastActivity);
      if (idle > const Duration(hours: 2) ||
          (room.finished && idle > const Duration(minutes: 30))) {
        room.botTimer?.cancel();
        rooms.remove(room.code);
      }
    }
  }

  // ---- Sending ----

  void _broadcastRoom(Room room) {
    for (final m in room.members) {
      m.send(roomMessage(room, m));
    }
  }

  Map<String, Object?> roomMessage(Room room, Session to) => {
    't': 'room',
    'code': room.code,
    'game': room.def.id,
    'rated': room.rated,
    if (room.options != null) 'options': room.options,
    'started': room.started,
    'finished': room.finished,
    'host': room.host == to,
    'you': room.seatOf(to),
    'seats': [
      for (final x in room.seats)
        {
          'name': x.open ? null : x.name,
          'bot': x.bot,
          'named': x.player?.named ?? false,
          'away': x.disconnectedAt != null,
        },
    ],
    'spectators': room.spectators.length,
  };

  void _broadcastViews(Room room) {
    for (final m in room.members) {
      _sendView(room, m);
    }
  }

  void _sendView(Room room, Session to) {
    final game = room.game;
    if (game == null) return;
    to.send({'t': 'view', 'view': game.view(room.seatOf(to) ?? -1).toJson()});
  }

  // ---- Ids ----

  String _newCode() {
    const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    while (true) {
      final code = String.fromCharCodes([
        for (var i = 0; i < 5; i++)
          letters.codeUnitAt(_random.nextInt(letters.length)),
      ]);
      if (!rooms.containsKey(code)) return code;
    }
  }

  String _newId() =>
      List.generate(16, (_) => _random.nextInt(16).toRadixString(16)).join();
}

class _QueueEntry {
  final Session session;
  final int rating;
  final DateTime since;
  _QueueEntry(this.session, this.rating, this.since);
}

class _Oops implements Exception {
  final String message;
  _Oops(this.message);
}
