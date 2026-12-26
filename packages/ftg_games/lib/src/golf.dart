import 'dart:math';

import 'package:ftg_core/ftg_core.dart';

/// Golf, the six-card game, over [holes] holes.
///
/// Each player is dealt six cards face down in three columns of two, and
/// turns any two face up. On your turn take the top discard or draw from
/// the stock, then swap it for one of your six cards (which goes face up
/// onto the discards), or, if you drew it, discard it. When one player's
/// six cards are all face up, everyone else has one more turn, and the hole
/// is scored: Aces 1, twos −2, three to ten their number, Jacks and Queens
/// 10, Kings 0, and a column whose two cards match scores 0. Lowest total
/// after the last hole wins.
///
/// Places in a player's grid are 0 to 5; places 2c and 2c + 1 make
/// column c.
class SixCardGolf extends CardGame {
  static const gridSize = 6;
  static const flipsAtStart = 2;

  final int holes;
  final List<List<Card>> grids;
  final List<List<bool>> faceUp;
  final List<Card> stock = [];
  final List<Card> discard = [];
  final List<int> totals;
  final List<List<int>> history = [];
  final List<String?> lastAction;
  final List<bool> _ready;

  int hole = 1;
  int dealer;
  int turn = 0;

  /// The card the player to move has taken, and whether from the stock
  /// (only a card drawn from the stock may be thrown away).
  Card? held;
  bool heldFromStock = false;

  /// The player who turned their last card up this hole, if any.
  int? finisher;

  /// True while the scored hole stays on the table, until everyone is
  /// ready for the next.
  bool betweenHoles = false;

  SixCardGolf(super.names, {super.random, this.holes = 9})
    : grids = List.generate(names.length, (_) => <Card>[]),
      faceUp = List.generate(names.length, (_) => List.filled(gridSize, false)),
      totals = List.filled(names.length, 0),
      lastAction = List.filled(names.length, null),
      _ready = List.filled(names.length, false),
      dealer = 0 {
    if (names.length < 2 || names.length > 6) {
      throw ArgumentError('Golf needs 2 to 6 players');
    }
    dealer = random.nextInt(names.length);
    _deal();
  }

  @override
  String get gameId => 'golf';

  /// Points for one card.
  static int value(Card c) => switch (c.rank) {
    2 => -2,
    13 => 0,
    11 || 12 => 10,
    _ => c.rank,
  };

  /// Points for a grid: matching columns score nothing.
  static int score(List<Card> grid) {
    var total = 0;
    for (var c = 0; c < gridSize; c += 2) {
      if (grid[c].rank != grid[c + 1].rank) {
        total += value(grid[c]) + value(grid[c + 1]);
      }
    }
    return total;
  }

  /// The other place in [k]'s column.
  static int partner(int k) => k.isEven ? k + 1 : k - 1;

  int flipped(int seat) => faceUp[seat].where((u) => u).length;

  /// Still turning up the first two cards.
  bool get revealing =>
      !betweenHoles &&
      !isOver &&
      [
        for (var i = 0; i < names.length; i++) i,
      ].any((s) => flipped(s) < flipsAtStart);

  bool _over = false;

  @override
  bool get isOver => _over;

  void _deal() {
    stock
      ..clear()
      ..addAll(shuffledDeck(random));
    discard.clear();
    for (var s = 0; s < names.length; s++) {
      grids[s]
        ..clear()
        ..addAll([for (var k = 0; k < gridSize; k++) stock.removeLast()]);
      faceUp[s].fillRange(0, gridSize, false);
      lastAction[s] = null;
    }
    discard.add(stock.removeLast());
    held = null;
    heldFromStock = false;
    finisher = null;
    turn = (dealer + 1) % names.length;
    addLog('Hole $hole: everyone turns two cards face up.');
  }

  @override
  List<int> get awaiting {
    if (isOver) return const [];
    if (betweenHoles) {
      return [
        for (var s = 0; s < names.length; s++)
          if (!_ready[s]) s,
      ];
    }
    if (revealing) {
      return [
        for (var s = 0; s < names.length; s++)
          if (flipped(s) < flipsAtStart) s,
      ];
    }
    return [turn];
  }

  @override
  List<MoveOption> moves(int seat) {
    if (!awaiting.contains(seat)) return const [];
    if (betweenHoles) {
      return [
        MoveOption('next', hole == holes ? 'See the results' : 'Next hole'),
      ];
    }
    if (revealing) {
      return [
        for (var k = 0; k < gridSize; k++)
          if (!faceUp[seat][k])
            MoveOption(
              'flip:$k',
              'Turn this card up',
              pile: 'grid-$seat',
              index: k,
            ),
      ];
    }
    final h = held;
    if (h == null) {
      return [
        const MoveOption('draw', 'Draw from the stock', pile: 'stock'),
        MoveOption('take', 'Take ${discard.last.label}', pile: 'discard'),
      ];
    }
    return [
      for (var k = 0; k < gridSize; k++)
        MoveOption(
          'swap:$k',
          faceUp[seat][k]
              ? 'Swap ${h.label} for ${grids[seat][k].label}'
              : 'Swap ${h.label} for a face-down card',
          pile: 'grid-$seat',
          index: k,
        ),
      if (heldFromStock)
        MoveOption('discard', 'Discard ${h.label}', pile: 'discard'),
    ];
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final name = names[seat];
    final parts = moveId.split(':');
    switch (parts[0]) {
      case 'next':
        _ready[seat] = true;
        if (awaiting.isEmpty) _nextHole();
        return;
      case 'flip':
        faceUp[seat][int.parse(parts[1])] = true;
        if (!revealing) {
          addLog('${names[turn]} goes first.');
        }
        return;
      case 'draw':
        if (stock.isEmpty) _reshuffle();
        held = stock.removeLast();
        heldFromStock = true;
        lastAction[seat] = 'Drew a card';
        return;
      case 'take':
        held = discard.removeLast();
        heldFromStock = false;
        lastAction[seat] = 'Took ${held!.label}';
        addLog('$name took ${held!.label}.');
        return;
      case 'swap':
        final k = int.parse(parts[1]);
        final out = grids[seat][k];
        grids[seat][k] = held!;
        faceUp[seat][k] = true;
        discard.add(out);
        lastAction[seat] = 'Swapped in ${held!.label}';
        addLog('$name swapped ${held!.label} for ${out.label}.');
      case 'discard':
        discard.add(held!);
        lastAction[seat] = 'Discarded ${held!.label}';
        addLog('$name discarded ${held!.label}.');
    }
    held = null;
    heldFromStock = false;
    if (finisher == null && flipped(seat) == gridSize) {
      finisher = seat;
      addLog('$name has turned up every card: one more turn each.');
    }
    turn = (turn + 1) % names.length;
    if (turn == finisher) _scoreHole();
  }

  void _reshuffle() {
    final top = discard.removeLast();
    stock.addAll(discard..shuffle(random));
    discard
      ..clear()
      ..add(top);
    addLog('The discards were shuffled into the stock.');
  }

  void _scoreHole() {
    final scores = [for (final g in grids) score(g)];
    for (var s = 0; s < names.length; s++) {
      faceUp[s].fillRange(0, gridSize, true);
      totals[s] += scores[s];
      lastAction[s] = '${_signed(scores[s])} this hole';
    }
    history.add(scores);
    addLog(
      'Hole $hole: ${[for (var s = 0; s < names.length; s++) '${names[s]} ${_signed(scores[s])}'].join(', ')}.',
    );
    betweenHoles = true;
    _ready.fillRange(0, names.length, false);
  }

  void _nextHole() {
    betweenHoles = false;
    if (hole == holes) {
      _over = true;
      final best = totals.reduce(min);
      addLog(
        '${[for (var s = 0; s < names.length; s++)
          if (totals[s] == best) names[s]].join(' and ')} '
        'won with $best.',
      );
      return;
    }
    hole++;
    dealer = (dealer + 1) % names.length;
    _deal();
  }

  static String _signed(int n) => n > 0 ? '+$n' : '$n';

  @override
  List<int> get placements => CardGame.rankByScore(totals, lowWins: true);

  /// What [viewer] knows of [seat]'s grid: face-up cards, and their own.
  List<CardSlot> _gridSlots(int seat) => [
    for (var k = 0; k < gridSize; k++)
      faceUp[seat][k] ? CardSlot(grids[seat][k]) : const CardSlot.hidden(),
  ];

  /// Points showing in [seat]'s grid: face-up cards only.
  int showing(int seat) {
    var total = 0;
    for (var c = 0; c < gridSize; c += 2) {
      final a = faceUp[seat][c], b = faceUp[seat][c + 1];
      final ga = grids[seat][c], gb = grids[seat][c + 1];
      if (a && b && ga.rank == gb.rank) continue;
      if (a) total += value(ga);
      if (b) total += value(gb);
    }
    return total;
  }

  @override
  TableView view(int seat) {
    final ms = moves(seat);
    String status;
    if (isOver) {
      final best = totals.reduce(min);
      status = seat >= 0 && totals[seat] == best
          ? 'You win with $best!'
          : '${names[totals.indexOf(best)]} wins with $best.';
    } else if (betweenHoles) {
      status = seat >= 0 && !_ready[seat]
          ? 'Hole $hole scored. ${hole == holes ? 'See the results' : 'Next hole'} when you\'re ready.'
          : 'Waiting for the others.';
    } else if (revealing) {
      status = seat >= 0 && flipped(seat) < flipsAtStart
          ? 'Turn ${flipsAtStart - flipped(seat) == 2 ? 'two cards' : 'one more card'} face up.'
          : 'Waiting for the others to turn their cards up.';
    } else if (seat == turn) {
      status = held == null
          ? 'Take ${discard.last.label} or draw from the stock.'
          : heldFromStock
          ? 'Swap ${held!.label} for one of your cards, or discard it.'
          : 'Swap ${held!.label} for one of your cards.';
    } else {
      status = 'Waiting for ${names[turn]}.';
    }
    final order = [
      if (seat >= 0) seat,
      for (var s = 0; s < names.length; s++)
        if (s != seat) s,
    ];
    final h = held;
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var i = 0; i < names.length; i++)
          SeatView(
            seat: i,
            name: names[i],
            handCount: 0,
            detail: 'Total ${totals[i]}',
            toAct: awaiting.contains(i),
            lastAction: lastAction[i],
          ),
      ],
      piles: [
        PileView(
          id: 'stock',
          label: 'Stock',
          cards: [if (stock.isNotEmpty) const CardSlot.hidden()],
          count: stock.length,
        ),
        PileView(
          id: 'discard',
          label: 'Discards',
          cards: [if (discard.isNotEmpty) CardSlot(discard.last)],
          count: discard.length,
        ),
        PileView(
          id: 'held',
          label: h == null
              ? 'Taken card'
              : turn == seat
              ? 'Your card'
              : '${names[turn]}\'s card',
          cards: [
            if (h != null)
              turn == seat || !heldFromStock
                  ? CardSlot(h)
                  : const CardSlot.hidden(),
          ],
        ),
        for (final s in order)
          PileView(
            id: 'grid-$s',
            label: s == seat
                ? 'Your cards · ${showing(s)}'
                : '${names[s]} · ${showing(s)}',
            layout: PileLayout.row,
            capacity: gridSize,
            cards: _gridSlots(s),
          ),
      ],
      moves: ms,
      status: status,
      log: events,
      scores: [
        [
          'Player',
          for (var i = 0; i < history.length; i++) 'H${i + 1}',
          'Total',
        ],
        for (var s = 0; s < names.length; s++)
          [names[s], for (final h in history) '${h[s]}', '${totals[s]}'],
      ],
      over: isOver,
      extra: {
        'hole': hole,
        'holes': holes,
        'heldFromStock': heldFromStock,
        if (h != null && turn == seat) 'held': h.code,
        if (discard.isNotEmpty) 'discard': discard.last.code,
      },
    );
  }
}

/// Keeps low cards and makes pairs: takes a discard that pairs or is low,
/// swaps a card in where it pairs or beats the worst card showing, and
/// otherwise turns a face-down card over with a low card or throws the
/// card away.
class SixCardGolfBot extends Bot {
  final BotLevel level;
  const SixCardGolfBot([this.level = BotLevel.normal]);

  @override
  String choose(TableView view, Random rng) {
    final moves = view.moves;
    final ids = {for (final m in moves) m.id};
    if (ids.contains('next')) return 'next';
    final grid = view.pile('grid-${view.you}')!.cards;
    if (moves.first.id.startsWith('flip:')) {
      return moves[rng.nextInt(moves.length)].id;
    }
    if (level == BotLevel.easy && rng.nextDouble() < 0.25) {
      return moves[rng.nextInt(moves.length)].id;
    }
    if (ids.contains('draw')) {
      final top = Card.parse(view.extra['discard'] as String);
      return _place(grid, top) != null ? 'take' : 'draw';
    }
    final held = Card.parse(view.extra['held'] as String);
    final k = _place(grid, held);
    if (k != null) return 'swap:$k';
    if (ids.contains('discard')) return 'discard';
    // A discard taken must go somewhere: over the worst place.
    return 'swap:${_worst(grid)}';
  }

  /// Where [c] would help, or null: completing a column pair first, then
  /// replacing the worst face-up card it beats, then a face-down card if
  /// [c] is low.
  int? _place(List<CardSlot> grid, Card c) {
    for (var k = 0; k < grid.length; k++) {
      final other = grid[SixCardGolf.partner(k)].card;
      final here = grid[k].card;
      if (other != null &&
          other.rank == c.rank &&
          (here == null || here.rank != other.rank)) {
        return k;
      }
    }
    var worst = -1, worstValue = -99;
    for (var k = 0; k < grid.length; k++) {
      final here = grid[k].card;
      if (here == null) continue;
      final other = grid[SixCardGolf.partner(k)].card;
      if (other != null && other.rank == here.rank) continue;
      if (SixCardGolf.value(here) > worstValue) {
        worst = k;
        worstValue = SixCardGolf.value(here);
      }
    }
    if (worst >= 0 && SixCardGolf.value(c) < worstValue - 1) return worst;
    if (SixCardGolf.value(c) <= 4) {
      for (var k = 0; k < grid.length; k++) {
        if (grid[k].card == null) return k;
      }
    }
    return null;
  }

  int _worst(List<CardSlot> grid) {
    for (var k = 0; k < grid.length; k++) {
      if (grid[k].card == null) return k;
    }
    var worst = 0;
    for (var k = 1; k < grid.length; k++) {
      if (SixCardGolf.value(grid[k].card!) >
          SixCardGolf.value(grid[worst].card!)) {
        worst = k;
      }
    }
    return worst;
  }
}
