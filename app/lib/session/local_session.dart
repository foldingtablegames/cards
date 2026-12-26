import 'dart:async';
import 'dart:math';

import 'package:ftg_core/ftg_core.dart';

import 'dart:convert';

import 'package:ftg_games/ftg_games.dart';
import 'package:http/http.dart' as http;

import '../services/profile.dart';
import '../services/server.dart';

import 'game_session.dart';

/// You (seat 0) against computer players, all on this device.
class LocalSession extends GameSession {
  final GameDefinition def;
  final int players;
  final BotLevel level;
  final String playerName;

  /// House rules, for games that have them (Gin Rummy).
  final Map<String, Object?>? options;

  /// Each computer seat's play style, for games that use them (poker).
  final SeatStyles? styles;
  final Duration botDelay;
  final Random _random;
  late CardGame game;
  TableView? _view;
  String? _error;
  Timer? _timer;
  bool _disposed = false;

  static const botNames = [
    'Ada',
    'Bo',
    'Cy',
    'Dee',
    'Eli',
    'Flo',
    'Gus',
    'Hal',
  ];

  LocalSession(
    this.def, {
    required this.players,
    required this.level,
    required this.playerName,
    this.options,
    this.styles,
    this.botDelay = const Duration(milliseconds: 700),
    Random? random,
  }) : _random = random ?? Random() {
    _newGame();
  }

  void _newGame() {
    final names = [playerName, ...botNames.take(players - 1)];
    game = def.start(names, _random, options: options);
    _refresh();
  }

  @override
  TableView? get view => _view;
  @override
  String? get error => _error;

  void _refresh() {
    _view = game.view(0);
    if (!_disposed) notifyListeners();
    _scheduleBots();
  }

  void _scheduleBots() {
    _timer?.cancel();
    if (game.isOver) return;
    final seat = game.awaiting.where((s) => s != 0).firstOrNull;
    if (seat == null) return;
    // Bots wait while you still have a simultaneous move to make (passing),
    // except that they do their own passing straight away.
    _timer = Timer(game.awaiting.contains(0) ? Duration.zero : botDelay, () {
      if (_disposed) return;
      final bot = def.botFor(level, seat, styles: styles);
      game.play(seat, bot.choose(game.view(seat), _random));
      _refresh();
    });
  }

  @override
  void play(String moveId) {
    try {
      _error = null;
      game.play(0, moveId);
    } on IllegalMove catch (e) {
      _error = e.message;
    }
    _refresh();
    if (game.isOver) _postHighScore();
  }

  final List<String> _notes = [];
  bool _posted = false;

  @override
  List<String> get resultNotes => _notes;

  /// Solo games post winning scores to the high-score table for players
  /// with a username.
  Future<void> _postHighScore() async {
    if (_posted) return;
    _posted = true;
    final score = game.highScore(0);
    if (score == null || def.info.rating != RatingMode.highScore) return;
    if (!profile.named) {
      _notes.add('Pick a username to put scores like this on the leaderboard.');
      if (!_disposed) notifyListeners();
      return;
    }
    try {
      final res = await http.post(
        ServerConfig.api('highscores/${def.id}'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'name': profile.name,
          'token': profile.token,
          'score': score,
        }),
      );
      _notes.add(
        res.statusCode == 200
            ? 'Score posted to the leaderboard.'
            : "Couldn't post your score.",
      );
    } catch (_) {
      _notes.add("Couldn't reach the server to post your score.");
    }
    if (!_disposed) notifyListeners();
  }

  @override
  bool get canRematch => true;

  @override
  void rematch() {
    _posted = false;
    _notes.clear();
    _newGame();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
