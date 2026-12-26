import 'dart:math';

import 'package:ftg_core/ftg_core.dart';

/// One play in Cheat: the cards really put down, and what was claimed.
class CheatPlay {
  final int seat;
  final List<Card> cards;
  final int rank;
  const CheatPlay(this.seat, this.cards, this.rank);

  bool get honest => cards.every((c) => c.rank == rank);
}

/// Cheat (I Doubt It), for 3 to 6 players.
///
/// The whole deck is dealt. Players take turns putting one to four cards
/// face down on the pile, claiming they are the rank that's due: Aces,
/// then twos, and so on up to Kings and round again. They may lie. The
/// next player may call "Cheat!" before taking their turn: the cards are
/// shown, and whoever was wrong (the cheat, or the caller if the play was
/// honest) picks up the whole pile. First to get rid of every card wins,
/// once their last play has been accepted or survived a call; everyone
/// else is ranked by the cards left in their hand.
class Cheat extends CardGame {
  /// After this many plays the game stops and fewest cards wins.
  static const playLimit = 400;

  final List<List<Card>> hands;
  final List<Card> pile = [];
  final List<Card> selected = [];
  final List<String?> lastAction;

  int turn;

  /// The rank that must be claimed next (1 for Aces up to 13 for Kings).
  int due = 1;

  /// The last play, while the next player may still call it.
  CheatPlay? open;

  /// The cards shown by the last call, and whose they were.
  CheatPlay? shown;
  bool? shownHonest;

  int plays = 0;
  int? winner;

  Cheat(super.names, {super.random})
    : hands = List.generate(names.length, (_) => <Card>[]),
      lastAction = List.filled(names.length, null),
      turn = 0 {
    if (names.length < 3 || names.length > 6) {
      throw ArgumentError('Cheat needs 3 to 6 players');
    }
    final deck = shuffledDeck(random);
    for (var i = 0; i < deck.length; i++) {
      hands[i % names.length].add(deck[i]);
    }
    turn = random.nextInt(names.length);
    addLog('${names[turn]} goes first, with Aces.');
  }

  @override
  String get gameId => 'cheat';

  @override
  bool get isOver => winner != null || plays >= playLimit;

  @override
  List<int> get awaiting => isOver ? const [] : [turn];

  static String rankWord(int rank, {bool plural = false}) =>
      Card.rankWord(rank, plural: plural);

  static String claim(int n, int rank) =>
      '$n ${rankWord(rank, plural: n != 1).toLowerCase()}';

  @override
  List<MoveOption> moves(int seat) {
    if (isOver || seat != turn) return const [];
    final o = open;
    final callable = o != null && o.seat != seat;
    // The last player is out unless someone calls: nothing else to do.
    if (callable && hands[o.seat].isEmpty) {
      return [
        MoveOption('call', 'Cheat! (${claim(o.cards.length, o.rank)})'),
        const MoveOption('accept', 'Let it go'),
      ];
    }
    final seen = <String>{};
    return [
      if (callable)
        MoveOption('call', 'Cheat! (${claim(o.cards.length, o.rank)})'),
      if (selected.length < 4)
        for (final c in sortByRank(hands[seat]))
          if (seen.add(c.code))
            MoveOption('sel:${c.code}', 'Select ${c.label}', card: c.code),
      for (var i = 0; i < selected.length; i++)
        MoveOption(
          'unsel:${selected[i].code}',
          'Put back ${selected[i].label}',
          pile: 'selection',
          index: i,
        ),
      if (selected.isNotEmpty)
        MoveOption('play', 'Play ${claim(selected.length, due)}'),
    ];
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final name = names[seat];
    final parts = moveId.split(':');
    switch (parts[0]) {
      case 'call':
        _call(seat);
      case 'accept':
        _accept();
      case 'sel':
        // Choosing cards lets the last play stand.
        if (open != null) _accept();
        final c = Card.parse(parts[1]);
        hands[seat].remove(c);
        selected.add(c);
      case 'unsel':
        final c = Card.parse(parts[1]);
        selected.remove(c);
        hands[seat].add(c);
      case 'play':
        final p = CheatPlay(seat, List.of(selected), due);
        pile.addAll(selected);
        selected.clear();
        open = p;
        plays++;
        lastAction[seat] = 'Played ${claim(p.cards.length, p.rank)}';
        addLog('$name played ${claim(p.cards.length, p.rank)}.');
        due = due % 13 + 1;
        turn = (turn + 1) % names.length;
        if (plays >= playLimit) {
          addLog('That\'s enough plays: fewest cards wins.');
        }
    }
  }

  void _accept() {
    final o = open!;
    open = null;
    if (hands[o.seat].isEmpty) {
      winner = o.seat;
      addLog('${names[o.seat]} is out and wins!');
    }
  }

  void _call(int seat) {
    final o = open!;
    open = null;
    shown = o;
    shownHonest = o.honest;
    final cards = o.cards.map((c) => c.label).join(' ');
    final loser = o.honest ? seat : o.seat;
    hands[loser].addAll(pile);
    lastAction[seat] = 'Called cheat';
    addLog(
      '${names[seat]} called cheat: ${names[o.seat]} had $cards. '
      '${names[loser]} picks up ${pile.length} cards.',
    );
    pile.clear();
    if (o.honest && hands[o.seat].isEmpty) {
      winner = o.seat;
      addLog('${names[o.seat]} is out and wins!');
    }
  }

  int cardsHeld(int seat) =>
      hands[seat].length + (seat == turn ? selected.length : 0);

  @override
  List<int> get placements {
    final left = [for (var s = 0; s < names.length; s++) cardsHeld(s)];
    return CardGame.rankByScore([
      for (var s = 0; s < names.length; s++) s == winner ? -1 : left[s],
    ], lowWins: true);
  }

  @override
  TableView view(int seat) {
    final ms = moves(seat);
    final o = open;
    String status;
    if (isOver) {
      status = winner == null
          ? 'Time\'s up: fewest cards wins.'
          : winner == seat
          ? 'You\'re out. You win!'
          : '${names[winner!]} wins.';
    } else if (seat == turn) {
      if (o != null && o.seat != seat && hands[o.seat].isEmpty) {
        status =
            '${names[o.seat]} played their last cards, '
            '${claim(o.cards.length, o.rank)}. Call cheat or let it go.';
      } else if (o != null && o.seat != seat) {
        status =
            '${names[o.seat]} claims ${claim(o.cards.length, o.rank)}. '
            'Call cheat, or play ${rankWord(due, plural: true).toLowerCase()}.';
      } else {
        status =
            'Play one to four cards as ${rankWord(due, plural: true).toLowerCase()}.';
      }
    } else {
      status = 'Waiting for ${names[turn]}.';
    }
    final s = shown;
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var i = 0; i < names.length; i++)
          SeatView(
            seat: i,
            name: names[i],
            handCount: cardsHeld(i),
            detail: '${cardsHeld(i)} cards',
            toAct: !isOver && i == turn,
            lastAction: lastAction[i],
          ),
      ],
      hand: seat >= 0 ? sortByRank(hands[seat]) : const [],
      piles: [
        PileView(
          id: 'pile',
          label: o == null
              ? 'Pile · ${rankWord(due, plural: true)} next'
              : 'Pile · ${names[o.seat]}: ${claim(o.cards.length, o.rank)}',
          cards: [if (pile.isNotEmpty) const CardSlot.hidden()],
          count: pile.length,
        ),
        PileView(
          id: 'selection',
          label: seat == turn && selected.isNotEmpty
              ? 'To play as ${rankWord(due, plural: true).toLowerCase()}'
              : 'Selected',
          layout: PileLayout.row,
          capacity: 4,
          cards: [
            if (seat == turn)
              for (final c in selected) CardSlot(c),
          ],
        ),
        PileView(
          id: 'shown',
          label: s == null
              ? 'Last call'
              : '${names[s.seat]}\'s ${claim(s.cards.length, s.rank)}: '
                    '${shownHonest! ? 'true' : 'a lie'}',
          layout: PileLayout.row,
          capacity: 4,
          cards: [for (final c in s?.cards ?? const <Card>[]) CardSlot(c)],
        ),
      ],
      moves: ms,
      status: status,
      log: events,
      scores: isOver
          ? [
              ['Player', 'Cards left'],
              for (var i = 0; i < names.length; i++)
                [names[i], '${cardsHeld(i)}'],
            ]
          : const [],
      over: isOver,
      extra: {
        'due': due,
        'pile': pile.length,
        if (seat == turn) 'selected': [for (final c in selected) c.code],
        if (o != null)
          'claim': {'seat': o.seat, 'count': o.cards.length, 'rank': o.rank},
      },
    );
  }
}

/// Plays honestly when it can, all of the rank due; otherwise slips in one
/// card (two now and then) it can best spare. Calls cheat when the claim
/// can't be true given its own hand, and otherwise more often on big claims
/// and on a player about to go out.
class CheatBot extends Bot {
  final BotLevel level;
  const CheatBot([this.level = BotLevel.normal]);

  @override
  String choose(TableView view, Random rng) {
    final ids = {for (final m in view.moves) m.id};
    final hand = view.hand;
    final selected = [
      for (final c in (view.extra['selected'] as List? ?? const []))
        Card.parse(c as String),
    ];
    final claim = (view.extra['claim'] as Map?)?.cast<String, int>();
    // Decide on a call before choosing any cards.
    if (ids.contains('call') && selected.isEmpty && claim != null) {
      final held = hand.where((c) => c.rank == claim['rank']).length;
      final count = claim['count']!;
      final left = view.seats[claim['seat']!].handCount;
      var odds = 0.08 + 0.12 * (count - 1);
      if (left == 0) odds += 0.5;
      if (left > 0 && left <= 2) odds += 0.15;
      if (level == BotLevel.easy) odds *= 0.5;
      if (held + count > 4 && level != BotLevel.easy) return 'call';
      if (rng.nextDouble() < odds) return 'call';
      if (ids.contains('accept')) return 'accept';
    }
    final due = view.extra['due'] as int;
    final plan = _plan(hand, selected, due, rng);
    for (final c in plan) {
      if (!selected.contains(c)) return 'sel:${c.code}';
    }
    for (final c in selected) {
      if (!plan.contains(c)) return 'unsel:${c.code}';
    }
    return 'play';
  }

  /// The cards to play: every card of the rank due, or a bluff.
  List<Card> _plan(List<Card> hand, List<Card> selected, int due, Random rng) {
    final all = [...hand, ...selected];
    final honest = all.where((c) => c.rank == due).take(4).toList();
    if (honest.isNotEmpty) return honest;
    if (selected.isNotEmpty) return selected;
    // The card furthest from coming due again is the easiest to spare.
    int wait(Card c) => (c.rank - due) % 13;
    final spare = List.of(all)..sort((a, b) => wait(b) - wait(a));
    final n = spare.length > 2 && rng.nextDouble() < 0.25 ? 2 : 1;
    return spare.take(n).toList();
  }
}
