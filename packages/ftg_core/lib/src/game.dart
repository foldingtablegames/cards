import 'dart:math';

import 'view.dart';

/// A rules engine for one game in progress.
///
/// Every Folding Table game implements this, so the same code can run a game
/// on one device against computer players, or on the room server for an
/// online table. Moves are identified by string ids from [moves], which keeps
/// the network protocol and the UI the same for every game.
abstract class CardGame {
  /// Player names, one per seat.
  final List<String> names;
  final Random random;
  final List<String> _log = [];

  CardGame(this.names, {Random? random}) : random = random ?? Random();

  String get gameId;
  int get playerCount => names.length;

  /// Seats that have a move to make right now. Usually one seat, several
  /// when players act at the same time (passing in Hearts), none when over.
  List<int> get awaiting;

  /// What [seat] may do now. Empty when it is not their turn.
  List<MoveOption> moves(int seat);

  /// Plays [moveId] for [seat]. Throws [IllegalMove] if it is not allowed.
  void play(int seat, String moveId);

  /// What [seat] sees. Use -1 for a spectator.
  TableView view(int seat);

  bool get isOver;

  /// Finishing position for each seat once the game is over: 0 is first.
  /// Tied seats share a position. Partners share their team's position.
  List<int> get placements;

  /// Team number for each seat, or null if everyone plays for themselves.
  List<int>? get teams => null;

  /// A score to post to the high-score table for [seat], for games where a
  /// score means something across games (Solitaire). Null otherwise.
  int? highScore(int seat) => null;

  /// Recent events, newest last.
  List<String> get events => List.unmodifiable(_log);

  void addLog(String line) {
    _log.add(line);
    if (_log.length > 40) _log.removeAt(0);
  }

  /// Checks [moveId] is legal for [seat] and returns its option.
  MoveOption requireMove(int seat, String moveId) {
    for (final m in moves(seat)) {
      if (m.id == moveId) return m;
    }
    throw IllegalMove('Seat $seat cannot play "$moveId" now');
  }

  /// Placements from scores, higher is better unless [lowWins].
  static List<int> rankByScore(List<num> scores, {bool lowWins = false}) => [
    for (final s in scores) scores.where((o) => lowWins ? o < s : o > s).length,
  ];
}

class IllegalMove implements Exception {
  final String message;
  IllegalMove(this.message);
  @override
  String toString() => 'IllegalMove: $message';
}
