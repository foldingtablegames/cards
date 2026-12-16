import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

import 'trick.dart';

/// A lighter partnership Pinochle for four players.
///
/// The deck is two copies of 9 to Ace in each suit (48 cards, taken from two
/// standard decks), ranked A 10 K Q J 9. Twelve cards each. Players bid for
/// the right to name trump, starting at 20; once three have passed the high
/// bidder names trump and leads. Melds in each hand count automatically:
///
/// * Run (A 10 K Q J of trump) 15, royal marriage (K Q of trump) 4,
///   marriage (K Q of another suit) 2, dix (9 of trump) 1
/// * Pinochle (Q♠ J♦) 4, double pinochle 30
/// * Aces around 10, kings 8, queens 6, jacks 4 (one of each suit)
///
/// Players must follow suit, and trump if they can't. Aces, tens and kings
/// are worth a point each and the last trick 1 more (25 in all). Meld only
/// counts for a side that takes a trick. The bidding side must make its bid
/// with meld plus points or loses the bid. First side to [target] wins.
///
/// Lighter than full Pinochle: no passing cards, no need to beat the
/// winning card, and no double runs or "around" bonuses beyond one set.
class Pinochle extends TrickGame with Partnerships {
  final int target;
  final List<int> score = [0, 0];
  final List<List<int>> history = [];

  final List<int?> bids = List.filled(4, null);
  final List<bool> passed = List.filled(4, false);
  int highBid = 0;
  int? highBidder;
  bool namingTrump = false;
  final List<int> meld = [0, 0, 0, 0];
  final List<int> counters = [0, 0];

  static const minBid = 20;

  Pinochle(super.names, {super.random, this.target = 150}) {
    if (names.length != 4) throw ArgumentError('Pinochle needs 4 players');
    dealer = 3;
    deal();
  }

  @override
  String get gameId => 'pinochle';

  @override
  int get handSize => 12;

  static const ranks = [9, 11, 12, 13, 10, 1];

  @override
  List<Card> newDeck() => [
    for (var copy = 0; copy < 2; copy++)
      for (final s in Suit.values)
        for (final r in ranks) Card(r, s),
  ]..shuffle(random);

  @override
  int powerOf(Card c) => ranks.indexOf(c.rank) + 9;

  @override
  bool get mustTrump => true;

  @override
  List<Card> displayOrder(int seat) {
    final l = hands[seat].toList();
    l.sort((a, b) {
      if (a.suit != b.suit) return a.suit.index - b.suit.index;
      return powerOf(a) - powerOf(b);
    });
    return l;
  }

  static bool isCounter(Card c) => c.rank == 1 || c.rank == 10 || c.rank == 13;

  @override
  void dealt(List<Card> rest) {
    bids.fillRange(0, 4, null);
    passed.fillRange(0, 4, false);
    highBid = 0;
    highBidder = null;
    namingTrump = false;
    meld.fillRange(0, 4, 0);
    counters.fillRange(0, 2, 0);
    bidder = nextSeat(dealer);
    addLog(
      'Hand ${handNumber + 1}: ${names[dealer]} deals. Bidding starts at $minBid.',
    );
  }

  /// Meld in [hand] with [trump] as trump.
  static int meldValue(List<Card> hand, Suit trump) {
    int count(int rank, Suit s) =>
        hand.where((c) => c.rank == rank && c.suit == s).length;
    var total = 0;
    final runs = [1, 10, 13, 12, 11].map((r) => count(r, trump)).reduce(min);
    total += runs * 15;
    for (final s in Suit.values) {
      var m = min(count(13, s), count(12, s));
      if (s == trump) m -= runs;
      total += m * (s == trump ? 4 : 2);
    }
    total += count(9, trump);
    final pin = min(count(12, Suit.spades), count(11, Suit.diamonds));
    total += pin == 2 ? 30 : pin * 4;
    for (final (rank, pts) in [(1, 10), (13, 8), (12, 6), (11, 4)]) {
      if (Suit.values.every((s) => count(rank, s) > 0)) total += pts;
    }
    return total;
  }

  @override
  List<MoveOption> auctionMoves(int seat) {
    if (namingTrump) {
      return [
        for (final s in Suit.values)
          MoveOption(
            'trump:${s.letter}',
            'Trump ${s.symbol}',
            suit: s.letter,
            choice: 'Name trump',
            hint: 'You won the bid. Pick the trump suit.',
          ),
      ];
    }
    final next = highBidder == null ? minBid : highBid + 1;
    final stuck = passed.where((p) => p).length == 3 && highBidder == null;
    return [
      for (final b in {next, next + 1, next + 5})
        MoveOption('bid:$b', 'Bid $b', group: 'bid'),
      if (!stuck) const MoveOption('pass', 'Pass', group: 'pass'),
    ];
  }

  @override
  void playAuction(int seat, String id) {
    final parts = id.split(':');
    switch (parts[0]) {
      case 'pass':
        passed[seat] = true;
        addLog('${names[seat]} passes.');
      case 'bid':
        highBid = int.parse(parts[1]);
        highBidder = seat;
        bids[seat] = highBid;
        addLog('${names[seat]} bids $highBid.');
      case 'trump':
        trump = SuitInfo.fromLetter(parts[1]);
        namingTrump = false;
        for (var s = 0; s < 4; s++) {
          meld[s] = meldValue(hands[s], trump!);
        }
        addLog(
          '${names[highBidder!]} names ${TrickGame.suitName(trump!)}. Meld: ${[for (var t = 0; t < 2; t++) '${teamName(t)} ${teamMeld(t)}'].join(', ')}.',
        );
        startPlay(highBidder!);
        return;
    }
    final left = [
      for (var s = 0; s < 4; s++)
        if (!passed[s]) s,
    ];
    if (highBidder != null && left.length == 1) {
      namingTrump = true;
      bidder = highBidder;
      return;
    }
    var n = (seat + 1) % 4;
    while (passed[n]) {
      n = (n + 1) % 4;
    }
    bidder = n;
  }

  int teamMeld(int t) => meld[t] + meld[t + 2];

  final List<int> _teamTricks = [0, 0];

  @override
  void trickTaken(int winner, List<Card?> cards) {
    final t = teamOf(winner);
    counters[t] += cards.whereType<Card>().where(isCounter).length;
    _teamTricks[t]++;
    if (hands.every((h) => h.isEmpty)) counters[t] += 1;
  }

  @override
  void handFinished() {
    final bidTeam = teamOf(highBidder!);
    final row = [0, 0];
    for (var t = 0; t < 2; t++) {
      final m = _teamTricks[t] > 0 ? teamMeld(t) : 0;
      final total = m + counters[t];
      if (t == bidTeam && total < highBid) {
        row[t] = -highBid;
        addLog('${teamName(t)} go set: $total of $highBid. -$highBid.');
      } else {
        row[t] = total;
      }
      score[t] += row[t];
    }
    _teamTricks.fillRange(0, 2, 0);
    history.add(row);
    addLog(
      'Hand ${handNumber + 1}: ${teamName(0)} ${row[0]}, ${teamName(1)} ${row[1]}.',
    );
    handNumber++;
    if (score.any((s) => s >= target) && score[0] != score[1]) {
      finished = true;
      final w = score[0] > score[1] ? 0 : 1;
      addLog('${teamName(w)} win ${score[w]} to ${score[1 - w]}.');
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
    final top = trump == null
        ? (bids[seat] != null
              ? 'Bid ${bids[seat]}'
              : (passed[seat] ? 'Passed' : ''))
        : 'Meld ${meld[seat]} · Won ${tricksWon[seat]}';
    return '$top\nScore ${score[t]}${trump != null ? ' (+${counters[t]})' : ''}';
  }

  @override
  String? seatAction(int seat) {
    if (seat == highBidder && trump != null) return 'Bid $highBid';
    if (trump == null && seat == dealer) return 'Dealer';
    return null;
  }

  @override
  String statusFor(int seat) {
    if (finished) {
      final w = score[0] > score[1] ? 0 : 1;
      return seat >= 0 && teamOf(seat) == w
          ? 'You and ${names[partnerOf(seat)!]} win!'
          : '${teamName(w)} win.';
    }
    if (!playing) {
      if (seat != bidder) return 'Waiting for ${names[bidder!]}.';
      if (namingTrump) return 'You won the bid at $highBid. Name trump.';
      final best = Suit.values
          .map((s) => meldValue(hands[seat], s))
          .reduce(max);
      return '${highBidder == null ? 'Open the bidding' : 'High bid $highBid by ${names[highBidder!]}'}. Your best meld is $best.';
    }
    if (seat == turn) {
      final bidTeam = teamOf(highBidder!);
      final need = highBid - teamMeld(bidTeam) - counters[bidTeam];
      final goal = teamOf(seat) == bidTeam && need > 0
          ? ' Your side needs $need more.'
          : '';
      return '${led == null ? 'Your lead.' : 'Follow ${led!.suit.plural}, or trump.'}$goal';
    }
    return 'Waiting for ${names[turn]}.';
  }

  @override
  List<PileView> centerPiles(int seat) => [
    PileView(
      id: 'trump',
      label: trump == null ? 'Trump' : 'Trump ${trump!.symbol} · bid $highBid',
      capacity: 1,
      cards: const [],
    ),
  ];

  @override
  List<List<String>> get scoreSheet => [
    ['Team', for (var h = 0; h < history.length; h++) 'H${h + 1}', 'Total'],
    for (var t = 0; t < 2; t++)
      [teamName(t), for (final h in history) '${h[t]}', '${score[t]}'],
  ];

  @override
  Map<String, Object?> extraFor(int seat) => {
    'highBid': highBid,
    'highBidder': highBidder,
    'naming': namingTrump,
  };
}

class PinochleBot extends TrickBot {
  const PinochleBot([super.level]);

  @override
  String bid(TableView view, Random rng) {
    final hand = view.hand;
    Suit best = Suit.spades;
    var bestV = -1.0;
    for (final s in Suit.values) {
      final len = hand.where((c) => c.suit == s).length;
      final v = Pinochle.meldValue(hand, s) + len * 1.5;
      if (v > bestV) {
        bestV = v;
        best = s;
      }
    }
    if (view.extra['naming'] == true) return 'trump:${best.letter}';
    final aces = hand.where((c) => c.rank == 1).length;
    final tens = hand.where((c) => c.rank == 10).length;
    final meld = Pinochle.meldValue(hand, best);
    // Our share of the 25 points, plus a little for partner's meld.
    var limit = meld + 6 + aces * 1.5 + tens * 0.5 + 4;
    if (level == BotLevel.easy) limit += rng.nextInt(7) - 3;
    final bids = [
      for (final m in view.moves)
        if (m.id.startsWith('bid:')) int.parse(m.id.substring(4)),
    ]..sort();
    final canPass = view.moves.any((m) => m.id == 'pass');
    final highBidder = view.extra['highBidder'] as int?;
    // Don't outbid partner without a much better hand.
    if (highBidder == (view.you + 2) % 4) limit -= 6;
    if (!canPass || bids.first <= limit) return 'bid:${bids.first}';
    return 'pass';
  }
}
