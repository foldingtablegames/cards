import 'dart:math';

import 'package:ftg_core/ftg_core.dart';

/// Shared machinery for trick-taking games: dealing, following suit,
/// trumps, working out who took a trick, and a view of the table that keeps
/// the same shape all game.
///
/// A game adds its own auction (bids, calling trump, ordering up) through
/// [auctionMoves] and [playAuction], and its scoring through [handFinished].
/// Hearts uses it too, with the pass in place of an auction.
abstract class TrickGame extends CardGame {
  TrickGame(super.names, {super.random})
    : hands = List.generate(names.length, (_) => <Card>[]),
      trick = List.filled(names.length, null),
      tricksWon = List.filled(names.length, 0),
      sittingOut = List.filled(names.length, false);

  int get seatCount => names.length;

  final List<List<Card>> hands;

  /// Cards in the current trick, by seat.
  final List<Card?> trick;
  final List<int> trickOrder = [];
  List<Card?> lastTrick = const [];
  int? lastTrickWinner;
  final List<int> tricksWon;

  /// Seats that sit this hand out (a lone Euchre maker's partner).
  final List<bool> sittingOut;

  Suit? trump;
  int dealer = 0;
  int leader = 0;
  int turn = 0;
  int handNumber = 0;
  int tricksPlayed = 0;

  /// True while cards are being played to tricks; false during the auction
  /// and between hands.
  bool playing = false;
  bool finished = false;

  /// Seat whose turn it is in the auction, or null.
  int? bidder;

  // ---- Hooks -------------------------------------------------------------

  int get handSize;

  /// A shuffled deck for this game.
  List<Card> newDeck() => shuffledDeck(random);

  /// The suit a card belongs to for following suit (Euchre's left bower is a
  /// trump).
  Suit suitOf(Card c) => c.suit;

  /// How strong a card is within its suit.
  int powerOf(Card c) => c.aceHigh;

  /// Whether [seat] may lead [c] (Spades can't be led until broken).
  bool canLead(int seat, Card c) => true;

  /// Pinochle: a player who can't follow suit must trump if they can.
  bool get mustTrump => false;

  /// Partner of [seat], or null when everyone plays alone.
  int? partnerOf(int seat) => null;

  /// Seat that chooses the card for [seat] (Bridge: declarer plays dummy).
  int controllerOf(int seat) => seat;

  /// Whether [seat]'s side still wants to win tricks. Used by the bots.
  bool wantsTricks(int seat) => true;

  /// Called after dealing. Usually starts the auction.
  void dealt(List<Card> rest);

  List<MoveOption> auctionMoves(int seat);
  void playAuction(int seat, String id);

  /// Called when a trick is taken.
  void trickTaken(int winner, List<Card?> cards) {}

  /// Called when every card has been played. Score the hand, then either
  /// set [finished] or call [deal] for the next one.
  void handFinished();

  /// Status line for [seat].
  String statusFor(int seat);

  /// Two short lines under a seat's name.
  String seatDetail(int seat);

  /// The last thing a seat did ("Bid 4", "Pass").
  String? seatAction(int seat) => null;

  /// The last trick, in the middle of the table. Hearts shows the cards
  /// being passed in the same spot before play.
  PileView lastTrickPile(int seat) => PileView(
    id: 'lastTrick',
    label: lastTrickWinner == null
        ? 'Last trick'
        : 'Last trick (${names[lastTrickWinner!]})',
    layout: PileLayout.fan,
    capacity: seatCount,
    cards: [for (final c in lastTrick) CardSlot(c)],
  );

  /// Center piles besides the last trick. Must be the same list (with the
  /// same capacities) all game so the table doesn't shift.
  List<PileView> centerPiles(int seat) => const [];

  /// Rows of the score sheet.
  List<List<String>> get scoreSheet;

  /// Extra values for the view (bots read these).
  Map<String, Object?> extraFor(int seat) => const {};

  /// Placement scores, higher is better, one per seat.
  List<num> get standings;

  // ---- Flow --------------------------------------------------------------

  int nextSeat(int s) {
    var n = (s + 1) % seatCount;
    while (sittingOut[n]) {
      n = (n + 1) % seatCount;
    }
    return n;
  }

  int get activeSeats => sittingOut.where((x) => !x).length;

  /// Deals a new hand. [dealer] should already be set.
  void deal() {
    final deck = newDeck();
    for (var i = 0; i < seatCount; i++) {
      hands[i]
        ..clear()
        ..addAll(deck.sublist(i * handSize, (i + 1) * handSize));
      tricksWon[i] = 0;
      sittingOut[i] = false;
    }
    trick.fillRange(0, seatCount, null);
    trickOrder.clear();
    lastTrick = const [];
    lastTrickWinner = null;
    tricksPlayed = 0;
    trump = null;
    playing = false;
    dealt(deck.sublist(seatCount * handSize));
  }

  void startPlay(int lead) {
    bidder = null;
    playing = true;
    leader = turn = lead;
  }

  @override
  bool get isOver => finished;

  @override
  List<int> get awaiting {
    if (finished) return const [];
    if (playing) return [controllerOf(turn)];
    return bidder == null ? const [] : [bidder!];
  }

  Card? get led => trickOrder.isEmpty ? null : trick[trickOrder.first];

  /// Cards [seat] may play to the current trick.
  List<Card> legalCards(int seat) {
    final hand = hands[seat];
    final l = led;
    if (l == null) {
      final ok = hand.where((c) => canLead(seat, c)).toList();
      return ok.isEmpty ? hand.toList() : ok;
    }
    final follow = hand.where((c) => suitOf(c) == suitOf(l)).toList();
    if (follow.isNotEmpty) return follow;
    if (mustTrump && trump != null) {
      final trumps = hand.where((c) => suitOf(c) == trump).toList();
      if (trumps.isNotEmpty) return trumps;
    }
    return hand.toList();
  }

  /// True if [a] beats [b] when [b] is winning a trick led in [ledSuit].
  bool beats(Card a, Card b) {
    final sa = suitOf(a), sb = suitOf(b);
    if (sa == sb) return powerOf(a) > powerOf(b);
    return trump != null && sa == trump;
  }

  /// Seat currently winning the trick, or null if nothing is played.
  int? get winningSeat {
    if (trickOrder.isEmpty) return null;
    var best = trickOrder.first;
    for (final s in trickOrder.skip(1)) {
      if (beats(trick[s]!, trick[best]!)) best = s;
    }
    return best;
  }

  @override
  List<MoveOption> moves(int seat) {
    if (finished || seat < 0) return const [];
    if (!playing) return seat == bidder ? auctionMoves(seat) : const [];
    if (controllerOf(turn) != seat) return const [];
    final seen = <String>{};
    final cards = sortBySuit(legalCards(turn));
    final dummyHand = turn == seat ? null : displayOrder(turn);
    return [
      for (final c in cards)
        if (seen.add(c.code))
          MoveOption(
            'play:${c.code}',
            'Play ${c.label}',
            card: c.code,
            pile: dummyHand == null ? null : 'dummy',
            index: dummyHand?.indexOf(c),
          ),
    ];
  }

  /// [seat]'s hand in the order the table shows it.
  List<Card> displayOrder(int seat) => sortBySuit(hands[seat]);

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    if (moveId.startsWith('play:')) {
      playCard(turn, Card.parse(moveId.substring(5)));
    } else {
      playAuction(seat, moveId);
    }
  }

  void playCard(int seat, Card c) {
    hands[seat].remove(c);
    trick[seat] = c;
    trickOrder.add(seat);
    if (trickOrder.length == activeSeats) {
      _finishTrick();
    } else {
      turn = nextSeat(turn);
    }
  }

  void _finishTrick() {
    final winner = winningSeat!;
    tricksWon[winner]++;
    lastTrick = [for (final s in trickOrder) trick[s]];
    lastTrickWinner = winner;
    trickTaken(winner, List.of(trick));
    trick.fillRange(0, seatCount, null);
    trickOrder.clear();
    tricksPlayed++;
    leader = turn = winner;
    if (hands.every((h) => h.isEmpty) ||
        [
          for (var i = 0; i < seatCount; i++)
            if (!sittingOut[i]) hands[i].isEmpty,
        ].every((x) => x)) {
      playing = false;
      handFinished();
    }
  }

  // ---- View --------------------------------------------------------------

  String trickLabel(Card c) => c.label;

  /// Strength of a card across suits, for bots: trumps above everything.
  int strength(Card c) =>
      (trump != null && suitOf(c) == trump ? 100 : 0) + powerOf(c);

  @override
  List<int>? get teams => null;

  @override
  List<int> get placements => CardGame.rankByScore(standings);

  @override
  TableView view(int seat) {
    final legal = seat >= 0 && playing && controllerOf(turn) == seat
        ? legalCards(turn)
        : const <Card>[];
    final win = winningSeat;
    final beating = [
      for (final c in legal)
        if (win == null || beats(c, trick[win]!)) c.code,
    ];
    final strengths = <String, int>{
      for (final h in [hands[turn], if (seat >= 0) hands[seat]])
        for (final c in h) c.code: strength(c),
      for (final c in trick.whereType<Card>()) c.code: strength(c),
    };
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var i = 0; i < seatCount; i++)
          SeatView(
            seat: i,
            name: names[i],
            handCount: hands[i].length,
            detail: seatDetail(i),
            toAct: awaiting.contains(i) || (playing && turn == i),
            team: teams?[i],
            lastAction: seatAction(i),
          ),
      ],
      hand: seat >= 0 ? displayOrder(seat) : const [],
      piles: [
        for (var i = 0; i < seatCount; i++)
          PileView(
            id: 'played$i',
            label: names[i],
            owner: i,
            cards: [if (trick[i] != null) CardSlot(trick[i])],
          ),
        lastTrickPile(seat),
        ...centerPiles(seat),
      ],
      moves: moves(seat),
      status: statusFor(seat),
      log: events,
      scores: scoreSheet,
      over: finished,
      seatPileCards: 1,
      extra: {
        'trick': [for (final c in trick) c?.code],
        'leader': trickOrder.isEmpty ? turn : trickOrder.first,
        'turn': turn,
        'trump': trump?.letter,
        'winning': win,
        'beats': beating,
        'strength': strengths,
        'want': wantsTricks(turn),
        'partner': partnerOf(turn),
        'after': activeSeats - trickOrder.length - 1,
        'playing': playing,
        ...extraFor(seat),
      },
    );
  }

  /// Name of a suit for status lines: "♠ spades".
  static String suitName(Suit s) => '${s.symbol} ${s.name}';
}

/// Partnership helpers: seats 0 and 2 against 1 and 3.
mixin Partnerships on TrickGame {
  @override
  int? partnerOf(int seat) => (seat + 2) % 4;

  int teamOf(int seat) => seat % 2;

  @override
  List<int>? get teams => const [0, 1, 0, 1];

  String teamName(int team) => '${names[team]} & ${names[team + 2]}';
}

/// Plays cards sensibly in any [TrickGame]: wins cheaply when its side wants
/// tricks, ducks when it doesn't, and doesn't overtake its partner.
/// Games subclass it to add bidding.
class TrickBot extends Bot {
  final BotLevel level;
  const TrickBot([this.level = BotLevel.normal]);

  @override
  String choose(TableView view, Random rng) {
    final plays = view.moves.where((m) => m.id.startsWith('play:')).toList();
    if (plays.isEmpty) return bid(view, rng);
    if (level == BotLevel.easy && rng.nextDouble() < 0.3) {
      return plays[rng.nextInt(plays.length)].id;
    }
    return 'play:${pickCard(view, [for (final m in plays) m.card!])}';
  }

  /// Chooses an auction move. The default passes, or takes the first move.
  String bid(TableView view, Random rng) {
    final pass = view.moves.where((m) => m.id == 'pass');
    return pass.isNotEmpty ? 'pass' : view.moves.first.id;
  }

  static String pickCard(TableView view, List<String> legal) {
    final x = view.extra;
    final strength = (x['strength'] as Map).cast<String, int>();
    int s(String c) => strength[c] ?? 0;
    final beats = (x['beats'] as List).cast<String>().toSet();
    final want = x['want'] as bool? ?? true;
    final partner = x['partner'] as int?;
    final winning = x['winning'] as int?;
    final after = x['after'] as int? ?? 0;
    final trick = (x['trick'] as List).cast<String?>();
    final low = [...legal]..sort((a, b) => s(a) - s(b));
    final high = low.reversed.toList();
    final trumpLetter = x['trump'] as String?;
    bool isTrump(String c) => s(c) >= 100;

    if (trick.every((c) => c == null)) {
      // Leading.
      if (!want) return low.first;
      final sideAces = high.where(
        (c) => !isTrump(c) && s(c) >= 14 && (trumpLetter == null || true),
      );
      if (sideAces.isNotEmpty) return sideAces.first;
      final sideLow = low.where((c) => !isTrump(c));
      return sideLow.isNotEmpty ? sideLow.first : low.first;
    }
    final partnerWinning = partner != null && winning == partner;
    if (want) {
      if (partnerWinning) {
        final partnerCard = trick[partner];
        final safe =
            partnerCard != null && (after == 0 || s(partnerCard) >= 13);
        if (safe) {
          final nonBeat = low.where((c) => !beats.contains(c));
          return nonBeat.isNotEmpty ? nonBeat.first : low.first;
        }
      }
      if (beats.isNotEmpty) {
        final b = low.where(beats.contains).toList();
        // Win as cheaply as possible when last, or when trumping in.
        if (after == 0 || b.every(isTrump)) return b.first;
        return b.last;
      }
      return low.first;
    }
    // Ducking: the highest card that still loses, else the lowest.
    final losers = high.where((c) => !beats.contains(c));
    return losers.isNotEmpty ? losers.first : low.first;
  }
}

/// Rough number of tricks a hand should take, for bidding bots.
double estimateTricks(List<Card> hand, Suit? trump, {bool aceHigh = true}) {
  var t = 0.0;
  for (final s in Suit.values) {
    final cards = hand.where((c) => c.suit == s).toList()
      ..sort((a, b) => b.aceHigh - a.aceHigh);
    final len = cards.length;
    for (final c in cards) {
      if (c.aceHigh == 14) t += s == trump ? 1 : (len <= 6 ? 0.95 : 0.6);
      if (c.aceHigh == 13 && len >= 2) t += s == trump ? 0.9 : 0.7;
      if (c.aceHigh == 12 && len >= 3) t += s == trump ? 0.6 : 0.3;
    }
    if (s == trump) {
      final low = cards.where((c) => c.aceHigh < 12).length;
      t += max(0, len - 3) * 0.8 + (len >= 3 ? low * 0.15 : 0);
    } else if (trump != null) {
      final trumps = hand.where((c) => c.suit == trump).length;
      if (len == 0 && trumps > 0) t += min(trumps, 2) * 0.7;
      if (len == 1 && trumps > 1) t += 0.5;
    }
  }
  return t;
}
