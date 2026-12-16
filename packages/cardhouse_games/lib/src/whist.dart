import 'package:cardhouse_core/cardhouse_core.dart';

import 'trick.dart';

/// Partnership Whist for four players.
///
/// No bidding: the dealer's last card is turned up and its suit is trump.
/// Each side scores a point for every trick over six. First side to
/// [target] points wins (5 in short whist).
class Whist extends TrickGame with Partnerships {
  final int target;
  final List<int> score = [0, 0];
  Card? turnUp;
  final List<List<int>> history = [];

  Whist(super.names, {super.random, this.target = 5}) {
    if (names.length != 4) throw ArgumentError('Whist needs 4 players');
    dealer = 3;
    deal();
  }

  @override
  String get gameId => 'whist';

  @override
  int get handSize => 13;

  @override
  void dealt(List<Card> rest) {
    turnUp = hands[dealer].last;
    trump = turnUp!.suit;
    addLog(
      'Hand ${handNumber + 1}: ${names[dealer]} turns up ${turnUp!.label}. ${TrickGame.suitName(trump!)} are trump.',
    );
    startPlay(nextSeat(dealer));
  }

  @override
  List<MoveOption> auctionMoves(int seat) => const [];

  @override
  void playAuction(int seat, String id) {}

  @override
  void handFinished() {
    final taken = [tricksWon[0] + tricksWon[2], tricksWon[1] + tricksWon[3]];
    final pts = [for (final t in taken) t > 6 ? t - 6 : 0];
    for (var t = 0; t < 2; t++) {
      score[t] += pts[t];
    }
    history.add(pts);
    final w = taken[0] > taken[1] ? 0 : 1;
    addLog('${teamName(w)} take ${taken[w]} tricks (+${pts[w]}).');
    handNumber++;
    if (score.any((s) => s >= target)) {
      finished = true;
      final win = score[0] > score[1] ? 0 : 1;
      addLog('${teamName(win)} win ${score[win]} to ${score[1 - win]}.');
      return;
    }
    dealer = (dealer + 1) % 4;
    deal();
  }

  @override
  List<num> get standings => [for (var s = 0; s < 4; s++) score[teamOf(s)]];

  @override
  String seatDetail(int seat) {
    final t = teamOf(seat);
    final teamTricks = tricksWon[t] + tricksWon[t + 2];
    return 'Won ${tricksWon[seat]} (team $teamTricks)\nScore ${score[t]}';
  }

  @override
  String? seatAction(int seat) => seat == dealer ? 'Dealer' : null;

  @override
  String statusFor(int seat) {
    if (finished) {
      final w = score[0] > score[1] ? 0 : 1;
      return seat >= 0 && teamOf(seat) == w
          ? 'You and ${names[partnerOf(seat)!]} win!'
          : '${teamName(w)} win.';
    }
    if (seat == turn) {
      return led == null
          ? 'Your lead. ${TrickGame.suitName(trump!)} are trump.'
          : 'Follow ${led!.suit.plural} if you can.';
    }
    return 'Waiting for ${names[turn]}.';
  }

  @override
  List<PileView> centerPiles(int seat) => [
    PileView(
      id: 'trump',
      label: trump == null ? 'Trump' : 'Trump ${trump!.symbol}',
      capacity: 1,
      cards: [if (turnUp != null) CardSlot(turnUp)],
    ),
  ];

  @override
  List<List<String>> get scoreSheet => [
    ['Team', for (var h = 0; h < history.length; h++) 'H${h + 1}', 'Total'],
    for (var t = 0; t < 2; t++)
      [teamName(t), for (final h in history) '${h[t]}', '${score[t]}'],
  ];
}

class WhistBot extends TrickBot {
  const WhistBot([super.level]);
}
