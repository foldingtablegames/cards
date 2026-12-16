// ignore_for_file: avoid_print
// Plays hard vs easy matches and reports win rate and decision speed.
// Run with: dart run tool/ai_benchmark.dart [matches]
import 'dart:math';

import 'package:gin_rummy/ai/computer_player.dart';
import 'package:gin_rummy/ai/easy_player.dart';
import 'package:gin_rummy/ai/hard_player.dart';
import 'package:gin_rummy/ai/simulation.dart';

void main(List<String> args) {
  final n = args.isEmpty ? 200 : int.parse(args.first);
  var hardWins = 0, hands = 0;
  final sw = Stopwatch()..start();
  for (var seed = 0; seed < n; seed++) {
    final hardSeat = seed % 2;
    final players = <ComputerPlayer>[
      EasyPlayer(random: Random(seed + 5000)),
      EasyPlayer(random: Random(seed + 5000)),
    ];
    players[hardSeat] = HardPlayer(random: Random(seed));
    final m = simulateMatch(players, random: Random(seed + 7));
    hands += m.history.length;
    if (m.winner == hardSeat) hardWins++;
  }
  print(
    'Hard won $hardWins of $n matches '
    '(${(100 * hardWins / n).toStringAsFixed(1)}%), '
    '$hands hands, ${(sw.elapsedMilliseconds / hands).toStringAsFixed(1)} ms per hand',
  );
}
