import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

import 'trick.dart';

/// Oh Hell for 3 to 7 players.
///
/// Hands start big and shrink by one card each round down to a single card.
/// After the deal the next card is turned up for trump. Everyone bids
/// exactly how many tricks they'll take; the dealer bids last and may not
/// make the bids add up to the number of cards. Hit your bid exactly for
/// 10 points plus your bid; miss by any amount and score nothing.
class OhHell extends TrickGame {
  final List<int> roundSizes;
  final List<int> score;
  final List<int?> bids;
  Card? turnUp;
  final List<List<String>> history = [];

  OhHell(super.names, {super.random, int? startCards})
    : score = List.filled(names.length, 0),
      bids = List.filled(names.length, null),
      roundSizes = [
        for (var n = startCards ?? min(10, 51 ~/ names.length); n >= 1; n--) n,
      ] {
    if (names.length < 3 || names.length > 7) {
      throw ArgumentError('Oh Hell needs 3 to 7 players');
    }
    dealer = names.length - 1;
    deal();
  }

  @override
  String get gameId => 'oh-hell';

  int get round => handNumber;

  @override
  int get handSize => roundSizes[min(round, roundSizes.length - 1)];

  @override
  void dealt(List<Card> rest) {
    turnUp = rest.first;
    trump = turnUp!.suit;
    bids.fillRange(0, seatCount, null);
    bidder = nextSeat(dealer);
    addLog(
      'Round ${round + 1}: $handSize card${handSize == 1 ? '' : 's'}, ${TrickGame.suitName(trump!)} are trump.',
    );
  }

  int get bidTotal => bids.fold(0, (n, b) => n + (b ?? 0));

  /// The bid the dealer may not make, or null.
  int? forbiddenBid(int seat) {
    if (seat != dealer) return null;
    final f = handSize - bidTotal;
    return f >= 0 ? f : null;
  }

  @override
  List<MoveOption> auctionMoves(int seat) => [
    for (var b = 0; b <= handSize; b++)
      if (b != forbiddenBid(seat)) MoveOption('bid:$b', '$b', group: 'bid'),
  ];

  @override
  void playAuction(int seat, String id) {
    final b = int.parse(id.substring(4));
    bids[seat] = b;
    addLog('${names[seat]} bids $b.');
    if (seat == dealer) {
      startPlay(nextSeat(dealer));
    } else {
      bidder = nextSeat(seat);
    }
  }

  @override
  bool wantsTricks(int seat) => tricksWon[seat] < (bids[seat] ?? 0);

  @override
  void handFinished() {
    final row = <String>[];
    for (var s = 0; s < seatCount; s++) {
      final made = tricksWon[s] == bids[s];
      final pts = made ? 10 + bids[s]! : 0;
      score[s] += pts;
      row.add(made ? '+$pts' : '0');
    }
    history.add(row);
    final hit = [
      for (var s = 0; s < seatCount; s++)
        if (tricksWon[s] == bids[s]) names[s],
    ];
    addLog(
      'Round ${round + 1}: ${hit.isEmpty ? 'nobody' : hit.join(', ')} made their bid.',
    );
    handNumber++;
    if (handNumber >= roundSizes.length) {
      finished = true;
      final best = score.reduce(max);
      addLog('${names[score.indexOf(best)]} wins with $best.');
      return;
    }
    dealer = nextSeat(dealer);
    deal();
  }

  @override
  List<num> get standings => score;

  @override
  String seatDetail(int seat) {
    final b = bids[seat];
    return '${b == null ? 'Bid –' : 'Bid $b'} · Won ${tricksWon[seat]}\n${score[seat]} pts';
  }

  @override
  String? seatAction(int seat) => seat == dealer ? 'Dealer' : null;

  @override
  String statusFor(int seat) {
    if (finished) {
      final best = score.reduce(max);
      return seat >= 0 && score[seat] == best
          ? 'You win with $best!'
          : '${names[score.indexOf(best)]} wins with $best.';
    }
    if (!playing) {
      if (seat == bidder) {
        final f = forbiddenBid(seat);
        return 'Round ${round + 1}: bid your tricks (bids so far: $bidTotal of $handSize).${f == null ? '' : ' You can\'t bid $f.'}';
      }
      return 'Waiting for ${names[bidder!]} to bid.';
    }
    if (seat == turn) {
      final need = (bids[seat] ?? 0) - tricksWon[seat];
      final goal = need > 0
          ? 'You need $need more.'
          : need == 0
          ? 'Take no more tricks.'
          : 'You\'re over your bid.';
      return '${led == null ? 'Your lead.' : 'Follow ${led!.suit.plural} if you can.'} $goal';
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
    [
      'Player',
      for (var r = 0; r < history.length; r++) '${roundSizes[r]}',
      'Total',
    ],
    for (var s = 0; s < seatCount; s++)
      [names[s], for (final h in history) h[s], '${score[s]}'],
  ];

  @override
  Map<String, Object?> extraFor(int seat) => {
    'bids': bids,
    'handSize': handSize,
  };
}

class OhHellBot extends TrickBot {
  const OhHellBot([super.level]);

  @override
  String bid(TableView view, Random rng) {
    final trump = SuitInfo.fromLetter(view.extra['trump'] as String);
    final size = view.extra['handSize'] as int;
    var est = estimateTricks(view.hand, trump);
    // Small hands: high cards are worth less, everyone has few tricks.
    est *= size <= 3 ? 0.8 : 1.0;
    if (level == BotLevel.easy) est += rng.nextDouble() - 0.5;
    final want = est.round().clamp(0, size);
    final options = [
      for (final m in view.moves)
        if (m.id.startsWith('bid:')) int.parse(m.id.substring(4)),
    ];
    options.sort((a, b) => (a - want).abs() - (b - want).abs());
    return 'bid:${options.first}';
  }
}
