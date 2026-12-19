import 'dart:convert';
import 'dart:io';

import 'package:ftg_core/ftg_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_static/shelf_static.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'accounts.dart';
import 'lobby.dart';
import 'store.dart';

/// The version this server was built from, for `/api/health` and the app's
/// About screen (#83): `-DFTG_VERSION=0.2.1 -DFTG_BUILD=v0.2.1-rc2`.
const serverVersion = String.fromEnvironment('FTG_VERSION');
const serverBuild = String.fromEnvironment('FTG_BUILD');

class _SocketClient implements Client {
  final WebSocketChannel ws;
  _SocketClient(this.ws);
  @override
  void send(Map<String, Object?> message) => ws.sink.add(jsonEncode(message));
}

Response _json(Object? body, {int status = 200}) => Response(
  status,
  body: jsonEncode(body),
  headers: {'content-type': 'application/json'},
);

/// Lets the web app call the server from another origin (GitHub Pages).
Middleware cors() =>
    (inner) => (req) async {
      const headers = {
        'access-control-allow-origin': '*',
        'access-control-allow-methods': 'GET, POST, OPTIONS',
        'access-control-allow-headers': 'content-type',
      };
      if (req.method == 'OPTIONS') return Response.ok('', headers: headers);
      final res = await inner(req);
      return res.change(headers: headers);
    };

/// Unhandled handler exceptions become a 500 with the trace on stdout, where
/// the hosting platform's log view finds it. WebSocket handlers signal
/// upgrades by throwing [HijackException] — that one must pass through.
Middleware errors() =>
    (inner) => (req) async {
      try {
        return await inner(req);
      } on HijackException {
        rethrow;
      } on BadJson {
        return Response(400, body: 'Could not read that request body.');
      } catch (e, stack) {
        // The trace goes to stdout, where the hosting platform's log view
        // finds it; the response stays generic.
        stdout.writeln(
          '${DateTime.now().toUtc()} 500 ${req.method} ${req.url.path}\n'
          '$e\n$stack',
        );
        return Response.internalServerError(
          body: jsonEncode({'error': 'Internal server error'}),
          headers: {'content-type': 'application/json'},
        );
      }
    };

/// A request body that is not valid JSON.
class BadJson implements Exception {}

/// Reads the request body as JSON. Malformed bodies answer 400 instead of
/// surfacing as a 500.
Future<Map<String, Object?>> readJson(Request req) async {
  final raw = await req.readAsString();
  try {
    return jsonDecode(raw) as Map<String, Object?>;
  } on FormatException {
    throw BadJson();
  }
}

/// The whole server: JSON API, the WebSocket for tables, and optionally
/// the built web app from [webRoot].
Handler buildHandler(
  Lobby lobby, {
  String? webRoot,
  AccountConfig accounts = const AccountConfig(),
}) {
  final store = lobby.store;
  // Account routes first, then the rest of the API on the same router.
  final api = Accounts(store, lobby, config: accounts).routes()
    ..get(
      '/api/health',
      (Request _) => _json({
        'ok': true,
        'rooms': lobby.rooms.length,
        // Set when the release image is built (see the Dockerfile).
        if (serverVersion.isNotEmpty) 'version': serverVersion,
        if (serverBuild.isNotEmpty) 'build': serverBuild,
      }),
    )
    ..get(
      '/api/games',
      (Request _) => _json([
        for (final g in gameCatalog)
          {
            'id': g.id,
            'name': g.name,
            'min': g.minPlayers,
            'max': g.maxPlayers,
            'status': g.status.name,
          },
      ]),
    )
    // The server's play styles for poker computer players (#96), so the
    // app's games against the computer use the same ones.
    ..get('/api/play-styles', (Request _) {
      final book = lobby.playStyles.book;
      return _json({
        'rotation': book.rotation,
        'styles': [for (final s in book.styles.values) s.toJson()],
      });
    })
    ..get(
      '/api/names/<name>',
      (Request _, String name) => _json({
        'name': name,
        'valid': Store.validateName(name) == null,
        'available': Store.validateName(name) == null && !store.isTaken(name),
      }),
    )
    ..post('/api/names', (Request req) async {
      final body = await readJson(req);
      final name = (body['name'] as String? ?? '').trim();
      try {
        final token = store.claim(
          name,
          label: Store.cleanLabel(body['label'] as String?, 'First device'),
        );
        return _json({'name': name, 'token': token});
      } on BadName catch (e) {
        return _json({'error': e.reason}, status: 400);
      } on NameTaken {
        return _json({'error': 'That name is taken.'}, status: 409);
      }
    })
    ..get('/api/leaderboard/<game>', (Request req, String game) {
      final limit = int.tryParse(req.url.queryParameters['limit'] ?? '') ?? 50;
      return _json([
        for (final (name, s) in store.leaderboard(
          game,
          limit: limit.clamp(1, 200),
        ))
          {'name': name, 'rating': s.display, 'games': s.games, 'wins': s.wins},
      ]);
    })
    ..get(
      '/api/highscores/<game>',
      (Request _, String game) => _json([
        for (final h in store.highScores[game] ?? const <HighScore>[])
          {'name': h.name, 'score': h.score, 'at': h.at.toIso8601String()},
      ]),
    )
    ..post('/api/highscores/<game>', (Request req, String game) async {
      final body = await readJson(req);
      final name = body['name'] as String? ?? '',
          token = body['token'] as String? ?? '';
      final score = body['score'];
      final info = gameCatalog.where((g) => g.id == game).firstOrNull;
      if (info == null || info.rating != RatingMode.highScore) {
        return _json({'error': 'No high scores for that game.'}, status: 404);
      }
      if (store.verify(name, token) == null) {
        return _json({'error': 'Unknown name or token.'}, status: 403);
      }
      if (score is! int || score < 0) {
        return _json({'error': 'Bad score.'}, status: 400);
      }
      store.addHighScore(game, name, score);
      return _json({'ok': true});
    })
    ..get(
      '/ws',
      webSocketHandler((WebSocketChannel ws, String? _) {
        final session = lobby.connect(_SocketClient(ws));
        ws.stream.listen(
          (data) {
            try {
              final msg = jsonDecode(data as String) as Map<String, Object?>;
              lobby.handle(session, msg);
            } on FormatException {
              session.send({'t': 'error', 'message': 'Bad message'});
            }
          },
          onDone: () => lobby.disconnect(session),
          onError: (_) => lobby.disconnect(session),
        );
      }, pingInterval: const Duration(seconds: 20)),
    );

  Handler handler = api.call;
  if (webRoot != null && Directory(webRoot).existsSync()) {
    final files = createStaticHandler(webRoot, defaultDocument: 'index.html');
    handler = Cascade().add(api.call).add(files).handler;
  }
  return const Pipeline()
      .addMiddleware(cors())
      .addMiddleware(errors())
      .addHandler(handler);
}
