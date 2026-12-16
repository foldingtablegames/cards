import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

/// A Canasta meld: cards of one rank plus any wild cards.
class CanastaMeld {
  final int rank;
  final List<Card> cards = [];
  CanastaMeld(this.rank);

  int get wilds => cards.where(Canasta.isWild).length;
  int get naturals => cards.length - wilds;
  bool get isCanasta => cards.length >= 7;
  bool get isNatural => wilds == 0;
}

/// Canasta for 2 to 4 players (partners with four), played with two
/// standard decks and no jokers: the eight 2s are the only wild cards.
///
/// Melds are three or more cards of a rank (4 to Ace) with at least two
/// naturals and no more than three 2s. Seven cards make a canasta: 500 if
/// natural, 300 if mixed. Red 3s are laid out at once for 100 each (800
/// for all four) and replaced. Black 3s can't be taken and only melded
/// when going out. You may take the whole discard pile if you can meld its
/// top card: with two naturals from your hand when the pile is frozen (it
/// holds a 2, or your side hasn't melded yet), or also with one natural and
/// a 2, or onto your own meld, when it isn't. Your side's first meld must
/// be worth at least 50 (15 below zero, 90 from 1500, 120 from 3000). You
/// need a canasta to go out (100 bonus). Cards melded count for you, cards
/// left in hand against: 2s and Aces 20, 8 to King 10, 4 to 7 and black
/// 3s 5. First side to [target] wins.
class Canasta extends CardGame {
  final int target;
  final int maxHands;
  final List<List<Card>> hands;
  final List<String?> lastAction;
  final List<Card> stock = [];
  final List<Card> discard = [];
  final List<Card> selected = [];
  late final List<List<CanastaMeld>> melds;
  late final List<List<Card>> redThrees;
  late final List<int> score;
  final List<List<int>> history = [];

  int turn = 0;
  int dealer = 0;
  int handNumber = 0;
  bool drawing = true;
  bool finished = false;
  bool frozenByWild = false;

  static const meldSlots = 8;

  Canasta(super.names, {super.random, this.target = 5000, this.maxHands = 12})
    : hands = List.generate(names.length, (_) => <Card>[]),
      lastAction = List.filled(names.length, null) {
    if (names.length < 2 || names.length > 4) {
      throw ArgumentError('Canasta needs 2 to 4 players');
    }
    melds = List.generate(sideCount, (_) => <CanastaMeld>[]);
    redThrees = List.generate(sideCount, (_) => <Card>[]);
    score = List.filled(sideCount, 0);
    dealer = names.length - 1;
    _deal();
  }

  @override
  String get gameId => 'canasta';

  bool get partnerships => names.length == 4;
  int get sideCount => partnerships ? 2 : names.length;
  int sideOf(int seat) => partnerships ? seat % 2 : seat;
  String sideName(int side) =>
      partnerships ? '${names[side]} & ${names[side + 2]}' : names[side];

  @override
  List<int>? get teams => partnerships ? const [0, 1, 0, 1] : null;

  int get handSize => switch (names.length) {
    2 => 15,
    3 => 13,
    _ => 11,
  };
  int get drawCount => names.length == 2 ? 2 : 1;

  static bool isWild(Card c) => c.rank == 2;
  static bool isRedThree(Card c) => c.rank == 3 && c.suit.isRed;
  static bool isBlackThree(Card c) => c.rank == 3 && !c.suit.isRed;

  static int value(Card c) {
    if (c.rank == 2 || c.rank == 1) return 20;
    if (c.rank >= 8) return 10;
    if (c.rank >= 4) return 5;
    return isBlackThree(c) ? 5 : 100;
  }

  static String rankName(int rank) =>
      rank == 3 ? 'Black 3s' : Card.rankWord(rank, plural: true);

  // ---- Dealing -------------------------------------------------------------

  void _deal() {
    final deck = [...fullDeck(), ...fullDeck()]..shuffle(random);
    stock
      ..clear()
      ..addAll(deck);
    for (var s = 0; s < names.length; s++) {
      hands[s].clear();
      for (var i = 0; i < handSize; i++) {
        hands[s].add(stock.removeLast());
      }
      _layRedThrees(s);
    }
    for (final m in melds) {
      m.clear();
    }
    for (final r in redThrees) {
      r.clear();
    }
    discard.clear();
    frozenByWild = false;
    var up = stock.removeLast();
    discard.add(up);
    while (isWild(up) || isRedThree(up)) {
      frozenByWild = true;
      up = stock.removeLast();
      discard.add(up);
    }
    selected.clear();
    lastAction.fillRange(0, names.length, null);
    turn = (dealer + 1) % names.length;
    drawing = true;
    addLog('Hand ${handNumber + 1}: ${names[dealer]} deals.');
  }

  /// Moves red 3s from [seat]'s hand to the table and replaces them.
  void _layRedThrees(int seat) {
    while (true) {
      final r = hands[seat].where(isRedThree).toList();
      if (r.isEmpty || stock.isEmpty) {
        for (final c in r) {
          hands[seat].remove(c);
          redThrees[sideOf(seat)].add(c);
        }
        return;
      }
      for (final c in r) {
        hands[seat].remove(c);
        redThrees[sideOf(seat)].add(c);
        if (stock.isNotEmpty) hands[seat].add(stock.removeLast());
      }
    }
  }

  // ---- Rules -------------------------------------------------------------

  int minimumFor(int side) {
    final s = score[side];
    if (s < 0) return 15;
    if (s < 1500) return 50;
    if (s < 3000) return 90;
    return 120;
  }

  bool hasMelded(int side) => melds[side].isNotEmpty;
  bool hasCanasta(int side) => melds[side].any((m) => m.isCanasta);
  bool frozenFor(int side) => frozenByWild || !hasMelded(side);
  CanastaMeld? meldOf(int side, int rank) =>
      melds[side].where((m) => m.rank == rank).firstOrNull;

  /// Splits [cards] into new melds for [side], or returns null if they
  /// don't make legal melds. Each rank needs two naturals; 2s are shared
  /// out, at most three to a meld. Black 3s only when [goingOut].
  static List<List<Card>>? partition(
    List<Card> cards, {
    required Set<int> taken,
    bool goingOut = false,
  }) {
    final wilds = cards.where(isWild).toList();
    final byRank = <int, List<Card>>{};
    for (final c in cards.where((c) => !isWild(c))) {
      if (isRedThree(c)) return null;
      byRank.putIfAbsent(c.rank, () => []).add(c);
    }
    if (byRank.isEmpty) return null;
    final groups = <List<Card>>[];
    for (final e in byRank.entries) {
      if (taken.contains(e.key) || e.value.length < 2) return null;
      if (e.key == 3 && !goingOut) return null;
      groups.add(e.value.toList());
    }
    groups.sort((a, b) => a.length - b.length);
    var w = 0;
    for (final g in groups) {
      if (g.length == 2) {
        if (g.first.rank == 3 || w >= wilds.length) return null;
        g.add(wilds[w++]);
      }
    }
    for (final g in groups.reversed) {
      while (w < wilds.length &&
          g.first.rank != 3 &&
          g.where(isWild).length < 3) {
        g.add(wilds[w++]);
      }
    }
    if (w < wilds.length) return null;
    return groups;
  }

  static int total(List<Card> cards) => cards.fold(0, (n, c) => n + value(c));

  /// Whether [cards] can be added to [m].
  static bool canAdd(CanastaMeld m, List<Card> cards) {
    if (m.rank == 3 || cards.isEmpty) return false;
    if (cards.any((c) => !isWild(c) && c.rank != m.rank)) return false;
    return m.wilds + cards.where(isWild).length <= 3;
  }

  /// Whether [seat] may be left with no cards (going out).
  bool canGoOut(int seat) => hasCanasta(sideOf(seat));

  List<List<Card>>? _meldPlan(int seat) {
    final side = sideOf(seat);
    final goingOut = hands[seat].isEmpty;
    final p = partition(
      selected,
      taken: {for (final m in melds[side]) m.rank},
      goingOut: goingOut,
    );
    if (p == null) return null;
    if (!hasMelded(side) &&
        p.fold(0, (n, g) => n + total(g)) < minimumFor(side)) {
      return null;
    }
    if (goingOut) {
      // Going out needs a canasta, which may be one of these melds.
      if (!hasCanasta(side) && !p.any((g) => g.length >= 7)) return null;
    }
    return p;
  }

  /// The meld the top discard would go into, or null if it can't be taken.
  List<Card>? pickupPlan(int seat) {
    if (discard.isEmpty) return null;
    final top = discard.last;
    if (isWild(top) || isBlackThree(top)) return null;
    final side = sideOf(seat);
    final hand = hands[seat];
    final nat = hand.where((c) => c.rank == top.rank).toList();
    final wild = hand.where(isWild).toList();
    final existing = meldOf(side, top.rank);
    bool keeps(List<Card> plan) =>
        canGoOut(seat) ||
        hand.length - (plan.length - 1) + discard.length - 1 >= 2;
    if (!frozenFor(side)) {
      if (existing != null && canAdd(existing, [top]) && keeps([top])) {
        return [top];
      }
    }
    if (existing != null) return null;
    if (nat.length >= 2) {
      final plan = [top, ...nat];
      if (!hasMelded(side)) {
        var i = 0;
        while (total(plan) < minimumFor(side) && i < wild.length && i < 3) {
          plan.add(wild[i++]);
        }
        if (total(plan) < minimumFor(side)) return null;
      }
      // Without a canasta you must keep two cards: one to discard and one
      // to hold, since you can't go out.
      return keeps(plan) ? plan : null;
    }
    if (!frozenFor(side) && nat.length == 1 && wild.isNotEmpty) {
      final plan = [top, nat.single, wild.first];
      return keeps(plan) ? plan : null;
    }
    return null;
  }

  // ---- Moves -------------------------------------------------------------

  @override
  bool get isOver => finished;

  @override
  List<int> get awaiting => finished ? const [] : [turn];

  @override
  List<MoveOption> moves(int seat) {
    if (finished || seat != turn) return const [];
    final side = sideOf(seat);
    if (drawing) {
      return [
        MoveOption(
          'draw',
          drawCount == 1 ? 'Draw' : 'Draw $drawCount',
          pile: 'stock',
        ),
        if (pickupPlan(seat) != null)
          const MoveOption('take', 'Take the pile', pile: 'discard'),
      ];
    }
    final seen = <String>{};
    final left = hands[seat].length;
    // Laying cards down may not leave you unable to finish your turn.
    final mayLay = left >= 2 || canGoOut(seat) || left == 0;
    final out = left == 0;
    return [
      for (final c in displayOrder(hands[seat]))
        if (seen.add(c.code))
          MoveOption('sel:${c.code}', 'Select ${c.label}', card: c.code),
      for (var i = 0; i < selected.length; i++)
        MoveOption(
          'unsel:${selected[i].code}',
          'Put back ${selected[i].label}',
          pile: 'selection',
          index: i,
        ),
      if (selected.isNotEmpty && mayLay && _meldPlan(seat) != null)
        MoveOption('meld', 'Meld ${selected.length} cards'),
      if (hasMelded(side))
        for (var k = 0; k < melds[side].length; k++)
          if (canAdd(melds[side][k], selected) &&
              (out ? canGoOut(seat) : mayLay))
            MoveOption(
              'add:$k',
              'Add to ${rankName(melds[side][k].rank)}',
              pile: 'meld$side-$k',
            ),
      // A last card that can't go out (rare: a red 3 drawn from an empty
      // stock) may still be thrown, ending the hand without the bonus.
      if (selected.length == 1 && (!out || canGoOut(seat) || _stranded(seat)))
        MoveOption('discard', 'Discard ${selected.single.label}', group: 'end'),
      if (selected.isNotEmpty)
        const MoveOption('clear', 'Clear', group: 'clear'),
    ];
  }

  bool _stranded(int seat) =>
      hands[seat].isEmpty && selected.length == 1 && !canGoOut(seat);

  static List<Card> displayOrder(List<Card> cards) {
    final l = cards.toList();
    int key(Card c) => isWild(c) ? 20 : (c.rank == 1 ? 14 : c.rank);
    l.sort(
      (a, b) =>
          key(a) != key(b) ? key(a) - key(b) : a.suit.index - b.suit.index,
    );
    return l;
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final side = sideOf(seat);
    final parts = moveId.split(':');
    switch (parts[0]) {
      case 'draw':
        for (var i = 0; i < drawCount && stock.isNotEmpty; i++) {
          hands[seat].add(stock.removeLast());
        }
        _layRedThrees(seat);
        drawing = false;
        lastAction[seat] = 'Drew';
      case 'take':
        final plan = pickupPlan(seat)!;
        final top = discard.removeLast();
        for (final c in plan.skip(1)) {
          hands[seat].remove(c);
        }
        final existing = meldOf(side, top.rank);
        if (existing != null) {
          existing.cards.addAll(plan);
        } else {
          melds[side].add(CanastaMeld(top.rank)..cards.addAll(plan));
        }
        hands[seat].addAll(discard);
        lastAction[seat] = 'Took ${discard.length + 1} cards';
        addLog('${names[seat]} takes the pile (${discard.length + 1} cards).');
        discard.clear();
        frozenByWild = false;
        drawing = false;
      case 'sel':
        final c = Card.parse(parts[1]);
        hands[seat].remove(c);
        selected.add(c);
      case 'unsel':
        final c = Card.parse(parts[1]);
        selected.remove(c);
        hands[seat].add(c);
      case 'clear':
        hands[seat].addAll(selected);
        selected.clear();
      case 'meld':
        for (final g in _meldPlan(seat)!) {
          melds[side].add(CanastaMeld(g.first.rank)..cards.addAll(g));
          addLog(
            '${names[seat]} melds ${rankName(g.first.rank).toLowerCase()} (${g.length}).',
          );
        }
        selected.clear();
        lastAction[seat] = 'Melded';
        if (hands[seat].isEmpty) _endHand(seat);
      case 'add':
        final m = melds[side][int.parse(parts[1])];
        m.cards.addAll(selected);
        selected.clear();
        lastAction[seat] = 'Added to ${rankName(m.rank).toLowerCase()}';
        if (m.isCanasta && m.cards.length == 7) {
          addLog(
            '${sideName(side)} complete a ${m.isNatural ? 'natural' : 'mixed'} canasta!',
          );
        }
        if (hands[seat].isEmpty) _endHand(seat);
      case 'discard':
        final c = selected.removeLast();
        discard.add(c);
        if (isWild(c)) frozenByWild = true;
        lastAction[seat] = 'Discarded ${c.label}';
        if (hands[seat].isEmpty) {
          _endHand(canGoOut(seat) ? seat : null);
          return;
        }
        turn = (turn + 1) % names.length;
        drawing = true;
        if (stock.isEmpty) {
          addLog('The stock is empty. The hand ends.');
          _endHand(null);
        }
    }
  }

  /// Ends the hand now, for tests.
  void debugEndHand(int? wentOut) => _endHand(wentOut);

  void _endHand(int? wentOut) {
    if (wentOut != null) addLog('${names[wentOut]} goes out!');
    final row = <int>[];
    for (var side = 0; side < sideCount; side++) {
      var pts = 0;
      for (final m in melds[side]) {
        pts += total(m.cards);
        if (m.isCanasta) pts += m.isNatural ? 500 : 300;
      }
      final reds =
          redThrees[side].length * 100 * (redThrees[side].length == 4 ? 2 : 1);
      pts += hasMelded(side) ? reds : -reds;
      if (wentOut != null && sideOf(wentOut) == side) pts += 100;
      for (var s = 0; s < names.length; s++) {
        if (sideOf(s) == side) pts -= total(hands[s]);
      }
      score[side] += pts;
      row.add(pts);
    }
    history.add(row);
    addLog(
      'Hand ${handNumber + 1}: ${[for (var s = 0; s < sideCount; s++) '${sideName(s)} ${row[s] >= 0 ? '+' : ''}${row[s]}'].join(', ')}.',
    );
    handNumber++;
    final top = score.reduce(max);
    if ((top >= target && score.where((s) => s == top).length == 1) ||
        handNumber >= maxHands) {
      finished = true;
      addLog('${sideName(score.indexOf(top))} win with $top.');
      return;
    }
    dealer = (dealer + 1) % names.length;
    _deal();
  }

  @override
  List<int> get placements {
    final ranks = CardGame.rankByScore(score);
    return [for (var s = 0; s < names.length; s++) ranks[sideOf(s)]];
  }

  // ---- View --------------------------------------------------------------

  String _status(int seat) {
    if (finished) {
      final top = score.reduce(max);
      final w = score.indexOf(top);
      return seat >= 0 && sideOf(seat) == w
          ? 'You win with $top!'
          : '${sideName(w)} win with $top.';
    }
    if (seat != turn) return 'Waiting for ${names[turn]}.';
    final side = sideOf(seat);
    if (drawing) {
      final take = pickupPlan(seat) != null;
      return take
          ? 'Draw, or take the pile with ${discard.last.label}.'
          : 'Draw from the stock.${frozenFor(side) ? ' The pile is frozen.' : ''}';
    }
    final need = hasMelded(side)
        ? ''
        : ' Your first meld needs ${minimumFor(side)}.';
    if (selected.isEmpty) {
      return 'Tap cards to meld, or one card to discard.$need';
    }
    if (_meldPlan(seat) != null) return 'Meld these cards, or keep picking.';
    if (selected.length == 1) {
      return 'Discard it, add it to a meld, or pick more.';
    }
    return 'Not a meld yet.$need';
  }

  @override
  TableView view(int seat) {
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var i = 0; i < names.length; i++)
          SeatView(
            seat: i,
            name: names[i],
            handCount: hands[i].length + (i == turn ? selected.length : 0),
            detail:
                '${melds[sideOf(i)].length} melds · ${melds[sideOf(i)].where((m) => m.isCanasta).length} canastas\nScore ${score[sideOf(i)]}',
            toAct: i == turn && !finished,
            team: teams?[i],
            lastAction: lastAction[i],
          ),
      ],
      hand: seat >= 0 ? displayOrder(hands[seat]) : const [],
      piles: [
        PileView(
          id: 'stock',
          label: 'Stock',
          count: stock.length,
          cards: [if (stock.isNotEmpty) const CardSlot(null)],
        ),
        PileView(
          id: 'discard',
          label: frozenByWild ? 'Frozen pile' : 'Discards',
          count: discard.length,
          cards: [for (final c in discard) CardSlot(c)],
        ),
        PileView(
          id: 'selection',
          label: seat == turn ? 'Selected' : '${names[turn]} is choosing',
          layout: PileLayout.fan,
          capacity: 6,
          cards: [
            if (seat == turn)
              for (final c in selected) CardSlot(c),
          ],
        ),
        for (var side = 0; side < sideCount; side++) ...[
          PileView(
            id: 'red3-$side',
            label: '${_whose(seat, side)} red 3s',
            layout: PileLayout.fan,
            capacity: 4,
            cards: [for (final c in redThrees[side]) CardSlot(c)],
          ),
          for (var k = 0; k < max(meldSlots, melds[side].length); k++)
            PileView(
              id: 'meld$side-$k',
              label: k < melds[side].length
                  ? _meldLabel(seat, side, melds[side][k])
                  : '',
              layout: PileLayout.fan,
              capacity: 4,
              cards: [
                if (k < melds[side].length)
                  for (final c in displayOrder(melds[side][k].cards))
                    CardSlot(c),
              ],
            ),
        ],
      ],
      moves: moves(seat),
      status: _status(seat),
      log: events,
      scores: [
        ['Side', for (var h = 0; h < history.length; h++) 'H${h + 1}', 'Total'],
        for (var s = 0; s < sideCount; s++)
          [sideName(s), for (final h in history) '${h[s]}', '${score[s]}'],
      ],
      over: finished,
      extra: {
        'drawing': drawing,
        'selected': [for (final c in selected) c.code],
        'side': seat >= 0 ? sideOf(seat) : null,
        'melds': [
          for (final m
              in seat >= 0 ? melds[sideOf(seat)] : const <CanastaMeld>[])
            {'rank': m.rank, 'size': m.cards.length, 'wilds': m.wilds},
        ],
        'theirRanks': [
          for (var s = 0; s < sideCount; s++)
            if (seat < 0 || s != sideOf(seat))
              for (final m in melds[s]) m.rank,
        ],
        'hasMelded': seat >= 0 && hasMelded(sideOf(seat)),
        'hasCanasta': seat >= 0 && hasCanasta(sideOf(seat)),
        'minimum': seat >= 0 ? minimumFor(sideOf(seat)) : 0,
        'discardSize': discard.length,
      },
    );
  }

  /// "Our", "Your", "Ada's", "Their": whose pile this is, from [seat]'s
  /// point of view.
  String _whose(int seat, int side) {
    if (seat >= 0 && sideOf(seat) == side) return partnerships ? 'Our' : 'Your';
    return partnerships ? 'Their' : "${names[side]}'s";
  }

  String _meldLabel(int seat, int side, CanastaMeld m) {
    final short = Card.rankName(m.rank);
    final who = _whose(seat, side);
    final tag = m.isCanasta
        ? (m.isNatural ? ' ★500' : ' ★300')
        : ' (${m.cards.length})';
    return '$who $short$tag';
  }
}

/// Takes the pile whenever it can, melds naturals as soon as it may, adds
/// to its melds, saves 2s to finish canastas, and throws black 3s and
/// lonely low cards.
class CanastaBot extends Bot {
  final BotLevel level;
  const CanastaBot([this.level = BotLevel.normal]);

  static List<Card> codes(Object? l) => [
    for (final c in l as List) Card.parse(c as String),
  ];

  @override
  String choose(TableView view, Random rng) {
    final ids = view.moves.map((m) => m.id).toSet();
    final x = view.extra;
    if (x['drawing'] == true) return ids.contains('take') ? 'take' : 'draw';
    if (level == BotLevel.easy &&
        rng.nextDouble() < 0.1 &&
        ids.contains('clear')) {
      return 'clear';
    }

    final selected = codes(x['selected']);
    final all = Canasta.displayOrder([...view.hand, ...selected]);
    final melds = [
      for (final m in x['melds'] as List) (m as Map).cast<String, int>(),
    ];
    final melded = x['hasMelded'] == true;
    final minimum = x['minimum'] as int;
    final ranks = {for (final m in melds) m['rank']!};

    // 1. Add naturals (and 2s to nearly finished melds) to our melds.
    for (var k = 0; k < melds.length; k++) {
      final m = melds[k];
      final add = all
          .where((c) => c.rank == m['rank'] && !Canasta.isWild(c))
          .toList();
      final wilds = all.where(Canasta.isWild).toList();
      if (add.isEmpty &&
          m['size']! >= 5 &&
          m['size']! < 7 &&
          m['wilds']! < 3 &&
          wilds.isNotEmpty) {
        add.add(wilds.first);
      }
      if (add.isEmpty) continue;
      while (add.isNotEmpty &&
          all.length - add.length < 2 &&
          x['hasCanasta'] != true) {
        add.removeLast();
      }
      if (add.isEmpty) continue;
      final step = _towards(selected, add);
      if (step != null) return step;
      if (ids.contains('add:$k')) return 'add:$k';
    }

    // 2. New melds of naturals.
    final byRank = <int, List<Card>>{};
    for (final c in all.where((c) => !Canasta.isWild(c) && c.rank != 3)) {
      byRank.putIfAbsent(c.rank, () => []).add(c);
    }
    final wilds = all.where(Canasta.isWild).toList();
    final plan = <Card>[];
    var w = 0;
    for (final e in byRank.entries) {
      if (ranks.contains(e.key)) continue;
      if (e.value.length >= 3) {
        plan.addAll(e.value);
      } else if (e.value.length == 2 &&
          w < wilds.length &&
          (!melded || level == BotLevel.hard)) {
        plan
          ..addAll(e.value)
          ..add(wilds[w++]);
      }
    }
    final keepOne = all.length - plan.length >= 2 || x['hasCanasta'] == true;
    if (plan.isNotEmpty &&
        keepOne &&
        (melded || Canasta.total(plan) >= minimum)) {
      final step = _towards(selected, plan);
      if (step != null) return step;
      if (ids.contains('meld')) return 'meld';
    }

    // 3. Discard.
    final pick = _discard(all, (x['theirRanks'] as List).cast<int>().toSet());
    if (selected.length == 1 &&
        selected.single == pick &&
        ids.contains('discard')) {
      return 'discard';
    }
    if (selected.isNotEmpty) return 'unsel:${selected.first.code}';
    if (ids.contains('sel:${pick.code}')) return 'sel:${pick.code}';
    return view.moves.firstWhere((m) => m.id.startsWith('sel:')).id;
  }

  static String? _towards(List<Card> selected, List<Card> plan) {
    final extra = selected.toList();
    final missing = <Card>[];
    for (final c in plan) {
      if (!extra.remove(c)) missing.add(c);
    }
    if (extra.isNotEmpty) return 'unsel:${extra.first.code}';
    if (missing.isNotEmpty) return 'sel:${missing.first.code}';
    return null;
  }

  static Card _discard(List<Card> all, Set<int> theirRanks) {
    double cost(Card c) {
      if (Canasta.isBlackThree(c)) return -100;
      if (Canasta.isWild(c)) return 1000;
      final same = all.where((o) => o.rank == c.rank).length;
      return same * 30 +
          (theirRanks.contains(c.rank) ? 50 : 0) +
          Canasta.value(c).toDouble();
    }

    final options = all.toList()
      ..sort((a, b) {
        final k = cost(a).compareTo(cost(b));
        return k != 0 ? k : a.id - b.id;
      });
    return options.first;
  }
}
