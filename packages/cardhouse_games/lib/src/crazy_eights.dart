import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

/// Crazy Eights, one round.
///
/// Deal 7 cards each with two players, 5 with more. Play a card matching
/// the suit or rank of the top discard, or an eight and name a new suit.
/// If you can't (or don't want to) play, draw one; you may play the card
/// you drew, otherwise pass. First to empty their hand wins; everyone else
/// is ranked by penalty points left in hand (eights 50, faces 10, aces 1).
class CrazyEights extends CardGame {
  final List<List<Card>> hands;
  final List<Card> stock;
  final List<Card> discard = [];
  late Suit activeSuit;
  int turn;
  Card? drawnThisTurn;
  int? winner;
  int _passesInARow = 0;
  final List<String?> lastAction;

  CrazyEights(super.names, {super.random})
    : hands = List.generate(names.length, (_) => <Card>[]),
      stock = [],
      turn = 0,
      lastAction = List.filled(names.length, null) {
    if (names.length < 2 || names.length > 7) {
      throw ArgumentError('Crazy Eights needs 2 to 7 players');
    }
    stock.addAll(shuffledDeck(random));
    final deal = names.length == 2 ? 7 : 5;
    for (var i = 0; i < deal; i++) {
      for (final h in hands) {
        h.add(stock.removeLast());
      }
    }
    // An eight can't be the starter: bury it and turn the next card.
    while (stock.last.rank == 8) {
      stock.insert(0, stock.removeLast());
    }
    discard.add(stock.removeLast());
    activeSuit = discard.last.suit;
    turn = random.nextInt(names.length);
    addLog('${discard.last} starts the pile. ${names[turn]} goes first.');
  }

  static int penalty(Card c) => c.rank == 8 ? 50 : (c.rank > 10 ? 10 : c.rank);

  @override
  String get gameId => 'crazy-eights';

  @override
  bool get isOver => winner != null || _passesInARow >= names.length;

  @override
  List<int> get awaiting => isOver ? const [] : [turn];

  Card get top => discard.last;

  bool canPlay(Card c) =>
      c.rank == 8 || c.suit == activeSuit || c.rank == top.rank;

  @override
  List<MoveOption> moves(int seat) {
    if (isOver || seat != turn) return const [];
    final hand = hands[seat];
    final playable = drawnThisTurn != null
        ? [if (canPlay(drawnThisTurn!)) drawnThisTurn!]
        : hand.where(canPlay).toList();
    return [
      for (final c in playable)
        if (c.rank == 8)
          for (final s in Suit.values)
            MoveOption(
              'play:${c.code}:${s.letter}',
              'Play ${c.label}, call ${s.plural} ${s.symbol}',
              card: c.code,
              suit: s.letter,
              choice: 'Eights are wild',
              hint: 'Pick the suit the next player must follow.',
            )
        else
          MoveOption('play:${c.code}', 'Play ${c.label}', card: c.code),
      if (drawnThisTurn == null && (stock.isNotEmpty || discard.length > 1))
        const MoveOption('draw', 'Draw a card', pile: 'stock'),
      if (drawnThisTurn != null || (stock.isEmpty && discard.length <= 1))
        const MoveOption('pass', 'Pass'),
    ];
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final name = names[seat];
    final parts = moveId.split(':');
    switch (parts[0]) {
      case 'play':
        final c = Card.parse(parts[1]);
        hands[seat].remove(c);
        discard.add(c);
        _passesInARow = 0;
        if (c.rank == 8) {
          activeSuit = SuitInfo.fromLetter(parts[2]);
          lastAction[seat] = 'Played ${c.label}, called ${activeSuit.symbol}';
          addLog('$name played ${c.label} and called ${activeSuit.plural}.');
        } else {
          activeSuit = c.suit;
          lastAction[seat] = 'Played ${c.label}';
          addLog('$name played ${c.label}.');
        }
        if (hands[seat].isEmpty) {
          winner = seat;
          addLog('$name is out and wins!');
          return;
        }
        _next();
      case 'draw':
        if (stock.isEmpty) _reshuffle();
        final c = stock.removeLast();
        hands[seat].add(c);
        drawnThisTurn = c;
        lastAction[seat] = 'Drew a card';
        addLog('$name drew a card.');
        if (!canPlay(c)) {
          // Nothing to decide: pass straight away.
          _passesInARow = 0;
          _next();
        }
      case 'pass':
        if (drawnThisTurn == null) _passesInARow++;
        lastAction[seat] = 'Passed';
        addLog('$name passed.');
        _next();
    }
  }

  void _reshuffle() {
    final topCard = discard.removeLast();
    stock.addAll(discard..shuffle(random));
    discard
      ..clear()
      ..add(topCard);
    addLog('The discard pile was shuffled into the stock.');
  }

  void _next() {
    drawnThisTurn = null;
    turn = (turn + 1) % names.length;
  }

  List<int> get penalties => [
    for (final h in hands) h.fold(0, (n, c) => n + penalty(c)),
  ];

  @override
  List<int> get placements {
    final p = penalties;
    return CardGame.rankByScore([
      for (var i = 0; i < p.length; i++) i == winner ? -1 : p[i],
    ], lowWins: true);
  }

  @override
  TableView view(int seat) {
    final mine = seat >= 0 ? sortBySuit(hands[seat], aceHigh: false) : <Card>[];
    final ms = moves(seat);
    String status;
    if (isOver) {
      status = winner != null
          ? (winner == seat ? 'You win!' : '${names[winner!]} wins.')
          : 'Nobody can play. Lowest penalty wins.';
    } else if (seat == turn) {
      status = drawnThisTurn != null
          ? 'Play the card you drew, or pass.'
          : 'Match ${activeSuit.plural} ${activeSuit.symbol} or ${Card.rankWord(top.rank, plural: true).toLowerCase()}, play an eight, or draw.';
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
            detail: '${hands[i].length} cards',
            toAct: !isOver && i == turn,
            lastAction: lastAction[i],
          ),
      ],
      hand: mine,
      piles: [
        PileView(
          id: 'stock',
          label: 'Stock',
          cards: [if (stock.isNotEmpty) const CardSlot.hidden()],
          count: stock.length,
        ),
        PileView(
          id: 'discard',
          label: top.rank == 8 && activeSuit != top.suit
              ? 'Called: ${activeSuit.symbol}'
              : 'Discard',
          cards: [CardSlot(top)],
          count: discard.length,
        ),
      ],
      moves: ms,
      status: status,
      log: events,
      scores: isOver
          ? [
              ['Player', 'Penalty'],
              for (var i = 0; i < names.length; i++)
                [names[i], '${penalties[i]}'],
            ]
          : const [],
      over: isOver,
      extra: {'activeSuit': activeSuit.letter, 'top': top.code},
    );
  }
}

/// Plays the card that keeps the most options: holds eights back, prefers
/// the suit it holds most of, and names its longest suit.
class CrazyEightsBot extends Bot {
  final BotLevel level;
  const CrazyEightsBot([this.level = BotLevel.normal]);

  @override
  String choose(TableView view, Random rng) {
    final moves = view.moves;
    if (level == BotLevel.easy && rng.nextDouble() < 0.3) {
      final plays = moves.where((m) => m.id.startsWith('play')).toList();
      if (plays.isNotEmpty) return plays[rng.nextInt(plays.length)].id;
    }
    final hand = view.hand;
    int suitCount(Suit s) =>
        hand.where((c) => c.suit == s && c.rank != 8).length;
    final minOpp = view.seats
        .where((s) => s.seat != view.you)
        .fold<int>(99, (m, s) => min(m, s.handCount));
    MoveOption? best;
    var bestScore = -1e9;
    for (final m in moves) {
      double score;
      if (m.id == 'draw') {
        score = -5;
      } else if (m.id == 'pass') {
        score = -10;
      } else {
        final parts = m.id.split(':');
        final c = Card.parse(parts[1]);
        if (c.rank == 8) {
          final called = SuitInfo.fromLetter(parts[2]);
          // Save eights unless someone is about to go out.
          score = (minOpp <= 2 ? 20 : -3) + suitCount(called).toDouble();
        } else {
          score = 10 + suitCount(c.suit) + CrazyEights.penalty(c) / 10;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = m;
      }
    }
    return best!.id;
  }
}
