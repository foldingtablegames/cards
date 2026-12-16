import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

import 'trick.dart';

/// Partnership Euchre for four players, with the 24 cards from 9 to Ace.
///
/// Five cards each and one turned up. Going round once, each player may
/// order the dealer to pick up the turned card, making its suit trump. If
/// everyone passes, players may name any other suit; the dealer must name
/// one if it gets back to them ("stick the dealer"). The maker may go alone.
///
/// The Jack of trump (right bower) is the highest card, then the other Jack
/// of the same colour (left bower), which counts as a trump. The makers
/// score 1 for 3 or 4 tricks and 2 for all five (4 if alone). If they're
/// euchred, the other side scores 2. First side to [target] wins.
class Euchre extends TrickGame with Partnerships {
  final int target;
  final List<int> score = [0, 0];
  final List<List<int>> history = [];
  Card? turnUp;

  /// 1: ordering up the turned card. 2: naming another suit. 3: the dealer
  /// discards after picking up.
  int callRound = 1;
  int? maker;
  bool alone = false;
  final List<String?> calls = List.filled(4, null);

  Euchre(super.names, {super.random, this.target = 10}) {
    if (names.length != 4) throw ArgumentError('Euchre needs 4 players');
    dealer = 3;
    deal();
  }

  @override
  String get gameId => 'euchre';

  @override
  int get handSize => 5;

  static const ranks = [9, 10, 11, 12, 13, 1];

  @override
  List<Card> newDeck() => [
    for (final s in Suit.values)
      for (final r in ranks) Card(r, s),
  ]..shuffle(random);

  static Suit sameColour(Suit s) => switch (s) {
    Suit.clubs => Suit.spades,
    Suit.spades => Suit.clubs,
    Suit.hearts => Suit.diamonds,
    Suit.diamonds => Suit.hearts,
  };

  bool isRight(Card c) => trump != null && c.rank == 11 && c.suit == trump;
  bool isLeft(Card c) =>
      trump != null && c.rank == 11 && c.suit == sameColour(trump!);

  @override
  Suit suitOf(Card c) => isLeft(c) ? trump! : c.suit;

  @override
  int powerOf(Card c) => isRight(c) ? 20 : (isLeft(c) ? 19 : c.aceHigh);

  @override
  List<Card> displayOrder(int seat) {
    final l = hands[seat].toList();
    l.sort((a, b) {
      final sa = suitOf(a), sb = suitOf(b);
      if (sa != sb) {
        if (sa == trump) return 1;
        if (sb == trump) return -1;
        return sa.index - sb.index;
      }
      return powerOf(a) - powerOf(b);
    });
    return l;
  }

  @override
  void dealt(List<Card> rest) {
    turnUp = rest.first;
    callRound = 1;
    maker = null;
    alone = false;
    calls.fillRange(0, 4, null);
    bidder = nextSeat(dealer);
    addLog(
      'Hand ${handNumber + 1}: ${names[dealer]} deals and turns up ${turnUp!.label}.',
    );
  }

  @override
  List<MoveOption> auctionMoves(int seat) {
    final up = turnUp!.suit;
    switch (callRound) {
      case 1:
        final verb = seat == dealer ? 'Pick up' : 'Order up';
        return [
          MoveOption('order', '$verb ${up.symbol}'),
          MoveOption('order-alone', '$verb ${up.symbol} alone', group: 'alone'),
          const MoveOption('pass', 'Pass', group: 'pass'),
        ];
      case 2:
        return [
          for (final s in Suit.values)
            if (s != up)
              MoveOption(
                'call:${s.letter}',
                'Call ${s.symbol}',
                suit: s.letter,
                choice: 'Name trump',
                hint: 'Pick trump for this hand. ${up.symbol} was turned down.',
              ),
          for (final s in Suit.values)
            if (s != up)
              MoveOption(
                'alone:${s.letter}',
                '${s.symbol} alone',
                group: 'alone',
                suit: s.letter,
                choice: 'Go alone',
                hint:
                    'Pick trump and play without your partner. ${up.symbol} was turned down.',
              ),
          if (seat != dealer) const MoveOption('pass', 'Pass', group: 'pass'),
        ];
      default:
        return [
          for (final c in hands[seat])
            MoveOption('discard:${c.code}', 'Discard ${c.label}', card: c.code),
        ];
    }
  }

  @override
  void playAuction(int seat, String id) {
    final parts = id.split(':');
    switch (parts[0]) {
      case 'pass':
        calls[seat] = 'Pass';
        addLog('${names[seat]} passes.');
        if (seat == dealer) {
          callRound = 2;
          calls.fillRange(0, 4, null);
          addLog('${turnUp!.label} is turned down.');
        }
        bidder = nextSeat(seat);
      case 'order' || 'order-alone':
        _make(seat, turnUp!.suit, parts[0] == 'order-alone');
        // The dealer picks up the card unless they're sitting out.
        if (!sittingOut[dealer]) {
          hands[dealer].add(turnUp!);
          callRound = 3;
          bidder = dealer;
        } else {
          _begin();
        }
      case 'call' || 'alone':
        _make(seat, SuitInfo.fromLetter(parts[1]), parts[0] == 'alone');
        _begin();
      case 'discard':
        hands[dealer].remove(Card.parse(parts[1]));
        addLog('${names[dealer]} picks up ${turnUp!.label} and discards.');
        _begin();
    }
  }

  void _make(int seat, Suit s, bool goAlone) {
    trump = s;
    maker = seat;
    alone = goAlone;
    calls[seat] = '${goAlone ? 'Alone ' : ''}${s.symbol}';
    if (goAlone) sittingOut[partnerOf(seat)!] = true;
    addLog(
      '${names[seat]} makes ${TrickGame.suitName(s)}${goAlone ? ' and goes alone' : ''}.',
    );
  }

  void _begin() {
    callRound = 0;
    startPlay(nextSeat(dealer));
  }

  @override
  void handFinished() {
    final m = teamOf(maker!);
    final taken = tricksWon[m] + tricksWon[m + 2];
    final pts = [0, 0];
    if (taken >= 3) {
      pts[m] = taken == 5 ? (alone ? 4 : 2) : 1;
      addLog(
        '${teamName(m)} take $taken tricks${taken == 5 ? ' (march!)' : ''}: +${pts[m]}.',
      );
    } else {
      pts[1 - m] = 2;
      addLog('${teamName(m)} are euchred! ${teamName(1 - m)} +2.');
    }
    for (var t = 0; t < 2; t++) {
      score[t] += pts[t];
    }
    history.add(pts);
    handNumber++;
    if (score.any((s) => s >= target)) {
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
    final role = seat == maker
        ? 'Maker${alone ? ' (alone)' : ''}'
        : sittingOut[seat]
        ? 'Sitting out'
        : 'Won ${tricksWon[seat]}';
    return '$role${seat == maker ? ' · Won ${tricksWon[seat]}' : ''}\nScore ${score[t]}';
  }

  @override
  String? seatAction(int seat) {
    if (calls[seat] != null) return calls[seat];
    return seat == dealer ? 'Dealer' : null;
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
      final who = bidder!;
      if (seat != who) {
        return callRound == 3
            ? 'Waiting for ${names[who]} to discard.'
            : 'Waiting for ${names[who]}.';
      }
      return switch (callRound) {
        1 =>
          seat == dealer
              ? 'Pick up ${turnUp!.label} to make ${turnUp!.suit.plural} trump, or pass.'
              : 'Order up ${turnUp!.label} to make ${turnUp!.suit.plural} trump, or pass.',
        2 =>
          seat == dealer
              ? 'You\'re stuck: name trump (not ${turnUp!.suit.plural}).'
              : 'Name trump (not ${turnUp!.suit.plural}), or pass.',
        _ => 'Discard a card.',
      };
    }
    if (seat == turn) {
      return led == null
          ? 'Your lead. ${TrickGame.suitName(trump!)} are trump.'
          : 'Follow ${suitOf(led!).plural} if you can.';
    }
    if (sittingOut[seat]) return 'Your partner is playing alone.';
    return 'Waiting for ${names[turn]}.';
  }

  @override
  List<PileView> centerPiles(int seat) => [
    PileView(
      id: 'trump',
      label: trump != null
          ? 'Trump ${trump!.symbol}'
          : (callRound == 1 ? 'Turned up' : 'Turned down'),
      capacity: 1,
      cards: [
        if (turnUp != null && trump == null)
          CardSlot(callRound == 1 ? turnUp : null),
      ],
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
    'turnUp': turnUp?.code,
    'callRound': callRound,
    'dealer': dealer,
  };
}

class EuchreBot extends TrickBot {
  const EuchreBot([super.level]);

  /// Rough strength of a hand if [trump] were trump.
  static double handValue(List<Card> hand, Suit trump) {
    final left = Euchre.sameColour(trump);
    var v = 0.0;
    for (final c in hand) {
      if (c.rank == 11 && c.suit == trump) {
        v += 3;
      } else if (c.rank == 11 && c.suit == left) {
        v += 2.5;
      } else if (c.suit == trump) {
        v += c.aceHigh == 14 ? 2 : (c.aceHigh >= 12 ? 1.5 : 1.2);
      } else if (c.aceHigh == 14) {
        v += 1;
      }
    }
    final suits = hand.map((c) => c.suit).toSet().length;
    if (suits <= 2) v += 0.5;
    return v;
  }

  @override
  String bid(TableView view, Random rng) {
    final x = view.extra;
    final round = x['callRound'] as int;
    final hand = view.hand;
    final noise = level == BotLevel.easy ? rng.nextDouble() * 2 - 1 : 0.0;
    if (round == 3) {
      // Throw away the weakest off-suit card.
      final strength = (x['strength'] as Map).cast<String, int>();
      final discards = view.moves.toList()
        ..sort((a, b) => (strength[a.card] ?? 0) - (strength[b.card] ?? 0));
      return discards.first.id;
    }
    if (round == 1) {
      final up = Card.parse(x['turnUp'] as String);
      final dealer = x['dealer'] as int;
      final me = view.you;
      final withUp = me == dealer ? [...hand, up] : hand;
      var v = handValue(withUp, up.suit) + noise;
      // Ordering up gives the card to an opponent unless dealer is partner.
      if (me != dealer && (me + 2) % 4 != dealer) v -= 0.7;
      if ((me + 2) % 4 == dealer) v += 0.5;
      if (v >= 9.5) return 'order-alone';
      return v >= 6.5 ? 'order' : 'pass';
    }
    Suit? best;
    var bestV = -1.0;
    for (final m in view.moves) {
      if (!m.id.startsWith('call:')) continue;
      final s = SuitInfo.fromLetter(m.id.substring(5));
      final v = handValue(hand, s);
      if (v > bestV) {
        bestV = v;
        best = s;
      }
    }
    final mustCall = !view.moves.any((m) => m.id == 'pass');
    bestV += noise;
    if (bestV >= 10) return 'alone:${best!.letter}';
    if (bestV >= 6.5 || mustCall) return 'call:${best!.letter}';
    return 'pass';
  }
}
