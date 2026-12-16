import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

/// Kings Corner for 2 to 4 players.
///
/// Seven cards each. Four cards go face up beside the stock (north, east,
/// south, west); Kings go to the corners. On your turn you draw a card,
/// then play as many as you like: build down in alternating colours on any
/// pile, put any card but a King on an empty side, put a King in an empty
/// corner, or move a whole side pile onto another pile it fits. First to
/// empty their hand wins the hand; everyone else takes a penalty point per
/// card (10 for a King). The game ends when someone reaches [target]
/// penalty points; lowest total wins.
class KingsCorner extends CardGame {
  static const sides = ['n', 'e', 's', 'w'];
  static const corners = ['nw', 'ne', 'se', 'sw'];
  static const pileNames = {
    'n': 'North',
    'e': 'East',
    's': 'South',
    'w': 'West',
    'nw': 'NW corner',
    'ne': 'NE corner',
    'se': 'SE corner',
    'sw': 'SW corner',
  };

  final int target;
  final List<List<Card>> hands;
  final List<int> score;
  final Map<String, List<Card>> piles = {
    for (final p in [...sides, ...corners]) p: <Card>[],
  };
  final List<Card> stock = [];
  final List<List<String>> history = [];
  final List<String?> lastAction;
  int turn = 0;
  int dealer = 0;
  int handNumber = 0;
  bool finished = false;

  /// Turns in a row that ended without a card being played, once the stock
  /// is gone. A full round of those ends the hand.
  int idleTurns = 0;
  bool playedThisTurn = false;

  KingsCorner(super.names, {super.random, this.target = 25})
    : hands = List.generate(names.length, (_) => <Card>[]),
      score = List.filled(names.length, 0),
      lastAction = List.filled(names.length, null) {
    if (names.length < 2 || names.length > 4) {
      throw ArgumentError('Kings Corner needs 2 to 4 players');
    }
    dealer = names.length - 1;
    _deal();
  }

  @override
  String get gameId => 'kings-corner';

  void _deal() {
    final deck = shuffledDeck(random);
    for (final h in hands) {
      h
        ..clear()
        ..addAll(deck.take(7));
      deck.removeRange(0, 7);
    }
    for (final p in piles.values) {
      p.clear();
    }
    for (final s in sides) {
      var c = deck.removeAt(0);
      while (c.rank == 13) {
        piles[corners.firstWhere((k) => piles[k]!.isEmpty)]!.add(c);
        c = deck.removeAt(0);
      }
      piles[s]!.add(c);
    }
    stock
      ..clear()
      ..addAll(deck);
    lastAction.fillRange(0, names.length, null);
    idleTurns = 0;
    turn = (dealer + 1) % names.length;
    addLog('Hand ${handNumber + 1}: ${names[dealer]} deals.');
    _startTurn();
  }

  void _startTurn() {
    playedThisTurn = false;
    if (stock.isNotEmpty) hands[turn].add(stock.removeLast());
  }

  static bool fits(Card c, Card onto) =>
      c.rank == onto.rank - 1 && c.suit.isRed != onto.suit.isRed;

  bool canPlace(Card c, String pile) {
    final p = piles[pile]!;
    if (p.isEmpty) return corners.contains(pile) ? c.rank == 13 : c.rank != 13;
    return fits(c, p.last);
  }

  bool canMove(String from, String to) {
    if (from == to || !sides.contains(from)) return false;
    final a = piles[from]!, b = piles[to]!;
    return a.isNotEmpty && b.isNotEmpty && fits(a.first, b.last);
  }

  @override
  bool get isOver => finished;

  @override
  List<int> get awaiting => finished ? const [] : [turn];

  @override
  List<MoveOption> moves(int seat) {
    if (finished || seat != turn) return const [];
    final all = [...sides, ...corners];
    return [
      for (final c in sortBySuit(hands[seat], aceHigh: false))
        for (final p in all)
          if (canPlace(c, p))
            MoveOption(
              'play:${c.code}:$p',
              'Play ${c.label} on ${pileNames[p]}',
              card: c.code,
            ),
      for (final a in sides)
        for (final b in all)
          if (canMove(a, b))
            MoveOption(
              'move:$a:$b',
              'Move ${pileNames[a]} onto ${pileNames[b]}',
              pile: a,
            ),
      const MoveOption('end', 'End turn'),
    ];
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final parts = moveId.split(':');
    switch (parts[0]) {
      case 'play':
        final c = Card.parse(parts[1]);
        hands[seat].remove(c);
        piles[parts[2]]!.add(c);
        playedThisTurn = true;
        lastAction[seat] = 'Played ${c.label}';
        if (hands[seat].isEmpty) {
          _handOver(seat);
          return;
        }
      case 'move':
        piles[parts[2]]!.addAll(piles[parts[1]]!);
        piles[parts[1]]!.clear();
        playedThisTurn = true;
        lastAction[seat] = 'Moved ${pileNames[parts[1]]}';
      case 'end':
        if (!playedThisTurn) lastAction[seat] = 'Passed';
        idleTurns = stock.isEmpty && !playedThisTurn ? idleTurns + 1 : 0;
        if (idleTurns >= names.length) {
          addLog('Nobody can play. The hand ends.');
          _handOver(null);
          return;
        }
        turn = (turn + 1) % names.length;
        _startTurn();
    }
  }

  static int penalty(Card c) => c.rank == 13 ? 10 : 1;

  void _handOver(int? winner) {
    final row = <String>[];
    for (var s = 0; s < names.length; s++) {
      final p = hands[s].fold(0, (n, c) => n + penalty(c));
      score[s] += p;
      row.add('$p');
    }
    history.add(row);
    if (winner != null) addLog('${names[winner]} goes out!');
    handNumber++;
    if (score.any((s) => s >= target)) {
      finished = true;
      final best = score.reduce(min);
      addLog('${names[score.indexOf(best)]} wins with $best.');
      return;
    }
    dealer = (dealer + 1) % names.length;
    _deal();
  }

  @override
  List<int> get placements => CardGame.rankByScore(score, lowWins: true);

  @override
  TableView view(int seat) {
    String status;
    if (finished) {
      final best = score.reduce(min);
      status = seat >= 0 && score[seat] == best
          ? 'You win with $best!'
          : '${names[score.indexOf(best)]} wins with $best.';
    } else if (seat == turn) {
      status =
          'Play down in alternating colours, Kings to the corners, or end your turn.';
    } else {
      status = 'Waiting for ${names[turn]}.';
    }
    PileView pile(String id) => PileView(
      id: id,
      label: pileNames[id]!,
      layout: PileLayout.fan,
      capacity: 4,
      cards: [for (final c in piles[id]!) CardSlot(c)],
    );
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var i = 0; i < names.length; i++)
          SeatView(
            seat: i,
            name: names[i],
            handCount: hands[i].length,
            detail: '${score[i]} penalty pts',
            toAct: i == turn && !finished,
            lastAction: lastAction[i],
          ),
      ],
      hand: seat >= 0 ? sortBySuit(hands[seat], aceHigh: false) : const [],
      piles: [
        pile('nw'),
        pile('n'),
        pile('ne'),
        pile('w'),
        PileView(
          id: 'stock',
          label: 'Stock',
          count: stock.length,
          cards: [if (stock.isNotEmpty) const CardSlot(null)],
        ),
        pile('e'),
        pile('sw'),
        pile('s'),
        pile('se'),
      ],
      moves: moves(seat),
      status: status,
      log: events,
      scores: [
        [
          'Player',
          for (var h = 0; h < history.length; h++) 'H${h + 1}',
          'Total',
        ],
        for (var s = 0; s < names.length; s++)
          [names[s], for (final h in history) h[s], '${score[s]}'],
      ],
      over: finished,
    );
  }
}

/// Moves piles to open spaces, gets Kings into corners, then plays out
/// as many cards as it can, high cards first.
class KingsCornerBot extends Bot {
  final BotLevel level;
  const KingsCornerBot([this.level = BotLevel.normal]);

  @override
  String choose(TableView view, Random rng) {
    final moves = view.moves;
    if (level == BotLevel.easy && rng.nextDouble() < 0.3) {
      return moves[rng.nextInt(moves.length)].id;
    }
    final pileMoves = moves.where((m) => m.id.startsWith('move:'));
    if (pileMoves.isNotEmpty) return pileMoves.first.id;
    final plays = moves.where((m) => m.id.startsWith('play:')).toList();
    if (plays.isEmpty) return 'end';
    int value(MoveOption m) {
      final parts = m.id.split(':');
      final c = Card.parse(parts[1]);
      final onEmpty = view.piles
          .firstWhere((p) => p.id == parts[2])
          .cards
          .isEmpty;
      // Kings to corners first, then building on piles, then empty sides.
      return (c.rank == 13 ? 100 : 0) + (onEmpty ? 0 : 20) + c.rank;
    }

    plays.sort((a, b) => value(b) - value(a));
    return plays.first.id;
  }
}
