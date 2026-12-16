import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

import 'trick.dart';

/// Partnership Spades for four players.
///
/// Everyone bids how many tricks they'll take (0 is Nil). Spades are always
/// trump and can't be led until one has been played, unless that's all you
/// have. A side that makes its combined bid scores 10 a trick bid plus 1 per
/// overtrick (a "bag"); ten bags cost 100. Falling short costs 10 a trick
/// bid. Nil scores 100 if you take no tricks, -100 if you take any. First
/// side to [target] wins.
class Spades extends TrickGame with Partnerships {
  final int target;
  final List<int> score = [0, 0];
  final List<int> bags = [0, 0];
  final List<int?> bids = List.filled(4, null);
  bool spadesBroken = false;
  final List<List<int>> history = [];

  Spades(super.names, {super.random, this.target = 500}) {
    if (names.length != 4) throw ArgumentError('Spades needs 4 players');
    dealer = 3;
    deal();
  }

  @override
  String get gameId => 'spades';

  @override
  int get handSize => 13;

  @override
  void dealt(List<Card> rest) {
    trump = Suit.spades;
    spadesBroken = false;
    bids.fillRange(0, 4, null);
    bidder = (dealer + 1) % 4;
    addLog('Hand ${handNumber + 1}: ${names[dealer]} deals. Bid your tricks.');
  }

  @override
  List<MoveOption> auctionMoves(int seat) => [
    for (var b = 0; b <= 13; b++)
      MoveOption('bid:$b', b == 0 ? 'Nil' : '$b', group: 'bid'),
  ];

  @override
  void playAuction(int seat, String id) {
    final b = int.parse(id.substring(4));
    bids[seat] = b;
    addLog('${names[seat]} bids ${b == 0 ? 'Nil' : b}.');
    if (bids.every((x) => x != null)) {
      startPlay((dealer + 1) % 4);
    } else {
      bidder = (seat + 1) % 4;
    }
  }

  @override
  bool canLead(int seat, Card c) => c.suit != Suit.spades || spadesBroken;

  @override
  void playCard(int seat, Card c) {
    if (c.suit == Suit.spades && !spadesBroken) {
      spadesBroken = true;
      addLog('Spades are broken.');
    }
    super.playCard(seat, c);
  }

  int teamBid(int t) => [t, t + 2].fold(0, (n, s) => n + (bids[s] ?? 0));

  @override
  bool wantsTricks(int seat) {
    if (bids[seat] == 0) return false;
    final t = teamOf(seat);
    final made = [
      t,
      t + 2,
    ].where((s) => bids[s] != 0).fold(0, (n, s) => n + tricksWon[s]);
    // Once the contract is made, avoid bags unless partner is nil.
    final partnerNil = bids[partnerOf(seat)!] == 0;
    return partnerNil || made < teamBid(t);
  }

  @override
  void handFinished() {
    final pts = [0, 0];
    for (var t = 0; t < 2; t++) {
      final members = [t, t + 2];
      var contract = 0, taken = 0, extra = 0;
      for (final s in members) {
        if (bids[s] == 0) {
          final ok = tricksWon[s] == 0;
          pts[t] += ok ? 100 : -100;
          addLog('${names[s]} ${ok ? 'made' : 'failed'} Nil.');
          extra += tricksWon[s];
        } else {
          contract += bids[s]!;
          taken += tricksWon[s];
        }
      }
      var newBags = extra;
      if (contract > 0) {
        if (taken >= contract) {
          pts[t] += 10 * contract + (taken - contract);
          newBags += taken - contract;
        } else {
          pts[t] -= 10 * contract;
        }
      } else {
        newBags += taken;
        pts[t] += taken;
      }
      bags[t] += newBags;
      while (bags[t] >= 10) {
        bags[t] -= 10;
        pts[t] -= 100;
        addLog('${teamName(t)} lose 100 for ten bags.');
      }
      score[t] += pts[t];
    }
    history.add(pts);
    addLog(
      'Hand ${handNumber + 1}: ${teamName(0)} ${_signed(pts[0])}, ${teamName(1)} ${_signed(pts[1])}.',
    );
    handNumber++;
    final top = score.reduce(max);
    if ((top >= target && score[0] != score[1]) ||
        score.any((s) => s <= -target)) {
      finished = true;
      final w = score[0] > score[1] ? 0 : 1;
      addLog('${teamName(w)} win ${score[w]} to ${score[1 - w]}.');
      return;
    }
    dealer = (dealer + 1) % 4;
    deal();
  }

  static String _signed(int n) => n >= 0 ? '+$n' : '$n';

  @override
  List<num> get standings => [for (var s = 0; s < 4; s++) score[teamOf(s)]];

  @override
  String seatDetail(int seat) {
    final b = bids[seat];
    final t = teamOf(seat);
    final bidText = b == null ? 'Bid –' : (b == 0 ? 'Nil' : 'Bid $b');
    return '$bidText · Won ${tricksWon[seat]}\nScore ${score[t]} · ${bags[t]} bags';
  }

  @override
  String? seatAction(int seat) =>
      seat == dealer && bidder != null ? 'Dealer' : null;

  @override
  String statusFor(int seat) {
    if (finished) {
      final w = score[0] > score[1] ? 0 : 1;
      return seat >= 0 && teamOf(seat) == w
          ? 'You and ${names[partnerOf(seat)!]} win!'
          : '${teamName(w)} win.';
    }
    if (!playing) {
      if (seat == bidder) {
        final p = bids[partnerOf(seat)!];
        return 'Your bid.${p == null ? '' : ' ${names[partnerOf(seat)!]} bid ${p == 0 ? 'Nil' : p}.'}';
      }
      return 'Waiting for ${names[bidder!]} to bid.';
    }
    if (seat == turn) {
      final l = led;
      if (l == null) {
        return spadesBroken
            ? 'Your lead.'
            : 'Your lead. Spades not broken yet.';
      }
      return 'Follow ${l.suit.plural} if you can.';
    }
    return 'Waiting for ${names[turn]}.';
  }

  @override
  List<List<String>> get scoreSheet => [
    ['Team', for (var h = 0; h < history.length; h++) 'H${h + 1}', 'Total'],
    for (var t = 0; t < 2; t++)
      [teamName(t), for (final h in history) '${h[t]}', '${score[t]}'],
  ];

  @override
  Map<String, Object?> extraFor(int seat) => {
    'bids': bids,
    'spadesBroken': spadesBroken,
  };
}

class SpadesBot extends TrickBot {
  const SpadesBot([super.level]);

  @override
  String bid(TableView view, Random rng) {
    final hand = view.hand;
    var est = estimateTricks(hand, Suit.spades);
    if (level == BotLevel.easy) est += rng.nextDouble() * 2 - 1;
    final bids = (view.extra['bids'] as List).cast<int?>();
    final partner = bids[(view.you + 2) % 4];
    final spades = hand.where((c) => c.suit == Suit.spades).toList();
    final highs = hand.where((c) => c.aceHigh >= 12).length;
    final canNil =
        partner != 0 &&
        highs == 0 &&
        spades.every((c) => c.aceHigh < 10) &&
        spades.length <= 3;
    if (canNil && level != BotLevel.easy) return 'bid:0';
    final b = est.round().clamp(1, 13);
    return 'bid:$b';
  }
}
