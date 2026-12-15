import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

/// Old Maid, played with a 52-card deck minus the Queen of Clubs, so the
/// Queen of Spades has no partner and is the Old Maid.
///
/// Deal every card. Everyone throws out their pairs. On your turn take one
/// card, unseen, from the next player to your left who still has cards, and
/// throw out a pair if it makes one. Players who run out of cards are safe.
/// Whoever is left holding the Old Maid loses.
class OldMaid extends CardGame {
  static const oldMaid = Card(12, Suit.spades);

  final List<List<Card>> hands;
  final List<int> pairs;

  /// Order in which players went out.
  final List<int> finished = [];
  int turn;
  final List<String?> lastAction;
  Card? lastTaken;

  OldMaid(super.names, {super.random})
    : hands = List.generate(names.length, (_) => <Card>[]),
      pairs = List.filled(names.length, 0),
      turn = 0,
      lastAction = List.filled(names.length, null) {
    if (names.length < 2 || names.length > 6) {
      throw ArgumentError('Old Maid needs 2 to 6 players');
    }
    final deck = shuffledDeck(random)..remove(const Card(12, Suit.clubs));
    for (var i = 0; i < deck.length; i++) {
      hands[i % names.length].add(deck[i]);
    }
    for (var i = 0; i < names.length; i++) {
      _discardPairs(i);
      hands[i].shuffle(random);
    }
    turn = random.nextInt(names.length);
    _checkOut();
    _skipFinished();
  }

  @override
  String get gameId => 'old-maid';

  List<int> get stillIn => [
    for (var i = 0; i < names.length; i++)
      if (hands[i].isNotEmpty) i,
  ];

  @override
  bool get isOver => stillIn.length <= 1;

  int? get loser => isOver && stillIn.isNotEmpty ? stillIn.single : null;

  @override
  List<int> get awaiting => isOver ? const [] : [turn];

  /// The player [seat] draws from: the next one to the left with cards.
  int victimOf(int seat) {
    for (var k = 1; k < names.length; k++) {
      final o = (seat + k) % names.length;
      if (hands[o].isNotEmpty) return o;
    }
    return seat;
  }

  @override
  List<MoveOption> moves(int seat) {
    if (isOver || seat != turn) return const [];
    final v = victimOf(seat);
    return [
      for (var i = 0; i < hands[v].length; i++)
        MoveOption(
          'take:$i',
          'Take card ${i + 1} from ${names[v]}',
          pile: 'from$v',
          index: i,
        ),
    ];
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final v = victimOf(seat);
    final i = int.parse(moveId.split(':')[1]);
    final c = hands[v].removeAt(i);
    hands[seat].add(c);
    lastTaken = c;
    lastAction[seat] = 'Took a card from ${names[v]}';
    final before = pairs[seat];
    _discardPairs(seat);
    addLog(
      pairs[seat] > before
          ? '${names[seat]} took a card from ${names[v]} and made a pair.'
          : '${names[seat]} took a card from ${names[v]}.',
    );
    // The holder shuffles so the Old Maid's position gives nothing away.
    hands[seat].shuffle(random);
    _checkOut();
    turn = (turn + 1) % names.length;
    _skipFinished();
  }

  void _discardPairs(int seat) {
    final h = hands[seat];
    for (var r = 1; r <= 13; r++) {
      var same = h.where((c) => c.rank == r).toList();
      while (same.length >= 2) {
        h.remove(same[0]);
        h.remove(same[1]);
        pairs[seat]++;
        same = same.sublist(2);
      }
    }
  }

  void _checkOut() {
    for (var i = 0; i < names.length; i++) {
      if (hands[i].isEmpty && !finished.contains(i)) {
        finished.add(i);
        addLog('${names[i]} is out of cards and safe.');
      }
    }
    if (isOver && loser != null) {
      addLog('${names[loser!]} is stuck with the Old Maid!');
    }
  }

  void _skipFinished() {
    if (isOver) return;
    while (hands[turn].isEmpty) {
      turn = (turn + 1) % names.length;
    }
  }

  @override
  List<int> get placements => [
    for (var i = 0; i < names.length; i++)
      finished.contains(i) ? finished.indexOf(i) : names.length - 1,
  ];

  @override
  TableView view(int seat) {
    final v = !isOver && seat >= 0 ? victimOf(seat) : -1;
    String status;
    if (isOver) {
      status = loser == seat
          ? 'You are stuck with the Old Maid.'
          : '${loser == null ? 'Nobody' : names[loser!]} is the Old Maid. ${finished.contains(seat) ? 'You are safe!' : ''}';
    } else if (seat == turn) {
      status = 'Take a card from ${names[v]}.';
    } else if (seat >= 0 && hands[seat].isEmpty) {
      status = 'You are safe. Watching the others.';
    } else {
      status = 'Waiting for ${names[turn]}.';
    }
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var i = 0; i < names.length; i++)
          SeatView(
            seat: i,
            name: names[i],
            handCount: hands[i].length,
            detail: hands[i].isEmpty ? 'Safe' : '${hands[i].length} cards',
            toAct: !isOver && i == turn,
            lastAction: lastAction[i],
          ),
      ],
      hand: seat >= 0 ? sortByRank(hands[seat]) : const [],
      piles: [
        // Always shown, in the middle, so the table doesn't shift when it
        // becomes your turn: the hand you will draw from next.
        PileView(
          id: v >= 0 && v != seat ? 'from$v' : 'from',
          label: v >= 0 && v != seat && hands[seat].isNotEmpty
              ? "${names[v]}'s hand"
              : 'Nothing to draw',
          layout: PileLayout.fan,
          capacity: 8,
          cards: [
            if (v >= 0 && v != seat && hands[seat].isNotEmpty)
              for (final _ in hands[v]) const CardSlot.hidden(),
          ],
        ),
      ],
      moves: moves(seat),
      status: status,
      log: events,
      scores: isOver
          ? [
              ['Player', 'Result'],
              for (var i = 0; i < names.length; i++)
                [names[i], i == loser ? 'Old Maid' : 'Safe'],
            ]
          : const [],
      over: isOver,
    );
  }
}

/// Old Maid has no strategy for the taker; this just picks a card.
class OldMaidBot extends Bot {
  const OldMaidBot();
  @override
  String choose(TableView view, Random rng) =>
      view.moves[rng.nextInt(view.moves.length)].id;
}
