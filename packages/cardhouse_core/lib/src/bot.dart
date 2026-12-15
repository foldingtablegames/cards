import 'dart:math';

import 'game.dart';
import 'view.dart';

enum BotLevel { easy, normal, hard }

/// A computer player. Bots only see a [TableView], the same thing a person
/// at that seat would see, so they cannot cheat.
abstract class Bot {
  const Bot();

  /// Picks one of [view.moves] and returns its id.
  String choose(TableView view, Random rng);
}

/// Picks any legal move. Good for tests and as a last resort.
class RandomBot extends Bot {
  const RandomBot();

  @override
  String choose(TableView view, Random rng) =>
      view.moves[rng.nextInt(view.moves.length)].id;
}

/// Plays a full game with bots in every seat. Used by tests and benchmarks.
/// Returns the number of moves made.
int playOut(
  CardGame game,
  Bot Function(int seat) botFor,
  Random rng, {
  int maxMoves = 100000,
}) {
  var n = 0;
  while (!game.isOver) {
    final awaiting = game.awaiting;
    if (awaiting.isEmpty) {
      throw StateError('Game is not over but nobody can move');
    }
    final seat = awaiting.first;
    final view = game.view(seat);
    if (view.moves.isEmpty) {
      throw StateError('Seat $seat is awaited but has no moves');
    }
    game.play(seat, botFor(seat).choose(view, rng));
    if (++n > maxMoves) throw StateError('Game did not finish');
  }
  return n;
}
