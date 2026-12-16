import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

/// Sets and runs from one standard deck: three or four of a rank, or three
/// or more in a row of one suit (Ace low or high, no wrapping round).
class StandardMelds {
  const StandardMelds();

  static bool isSet(List<Card> cards) =>
      cards.length >= 3 &&
      cards.length <= 4 &&
      cards.every((c) => c.rank == cards.first.rank) &&
      cards.map((c) => c.suit).toSet().length == cards.length;

  static bool isRun(List<Card> cards) {
    if (cards.length < 3) return false;
    if (cards.any((c) => c.suit != cards.first.suit)) return false;
    bool consecutive(List<int> ranks) {
      ranks.sort();
      for (var i = 1; i < ranks.length; i++) {
        if (ranks[i] != ranks[i - 1] + 1) return false;
      }
      return true;
    }

    return consecutive([for (final c in cards) c.rank]) ||
        consecutive([for (final c in cards) c.aceHigh]);
  }

  static bool isMeld(List<Card> cards) => isSet(cards) || isRun(cards);

  /// [meld] in the order it is shown: runs by rank, sets by suit.
  static List<Card> ordered(List<Card> meld) {
    if (!isRun(meld)) return sortBySuit(meld);
    final low = [for (final c in meld) c.rank]..sort();
    final aceLow = low.first == 1 && low.length > 1 && low[1] == 2;
    final l = meld.toList()
      ..sort((a, b) => aceLow ? a.rank - b.rank : a.aceHigh - b.aceHigh);
    return l;
  }

  /// Every meld that can be made from [cards], largest first.
  static List<List<Card>> findMelds(List<Card> cards) {
    final out = <List<Card>>[];
    final byRank = <int, List<Card>>{};
    for (final c in cards) {
      byRank.putIfAbsent(c.rank, () => []).add(c);
    }
    for (final g in byRank.values) {
      final distinct = {for (final c in g) c.suit: c}.values.toList();
      if (distinct.length >= 3) out.add(distinct.take(4).toList());
    }
    for (final s in Suit.values) {
      final suited = {
        for (final c in cards.where((c) => c.suit == s)) c.aceHigh: c,
      };
      if (suited.containsKey(14)) suited[1] = suited[14]!;
      var run = <Card>[];
      for (var r = 1; r <= 15; r++) {
        final c = suited[r];
        if (c != null && !run.contains(c)) {
          run.add(c);
        } else {
          if (run.length >= 3) out.add(run);
          run = c == null ? [] : [c];
        }
      }
    }
    out.sort((a, b) => b.length - a.length);
    return out;
  }
}

/// A meld on the table and who put each card there.
class TableMeld {
  final List<Card> cards = [];
  final List<int> by = [];
  final int owner;
  TableMeld(this.owner);

  void add(Card c, int seat) {
    cards.add(c);
    by.add(seat);
  }
}

/// Shared play for draw-and-discard rummy games: draw from the stock or
/// take from the discard pile, pick cards to meld or lay off on any meld,
/// then discard. Cards are chosen one tap at a time so the same moves work
/// for people, bots and the network.
abstract class RummyGame extends CardGame {
  RummyGame(super.names, {super.random})
    : hands = List.generate(names.length, (_) => <Card>[]),
      score = List.filled(names.length, 0),
      lastAction = List.filled(names.length, null);

  final List<List<Card>> hands;
  final List<int> score;
  final List<String?> lastAction;
  final List<Card> stock = [];
  final List<Card> discard = [];
  final List<TableMeld> melds = [];
  final List<Card> selected = [];
  final List<List<String>> history = [];

  int turn = 0;
  int dealer = 0;
  int handNumber = 0;
  bool drawing = true;
  bool finished = false;

  /// Card taken from the discard pile this turn, which may not be thrown
  /// straight back.
  Card? taken;

  /// Rummy 500: the card taken from inside the pile must be melded this turn.
  Card? mustUse;
  int? _takenFrom;
  List<Card> _takenCards = const [];

  static const meldSlots = 12;

  // ---- Hooks -------------------------------------------------------------

  int get handSize;
  int get maxHands => 30;

  /// Discard pile positions [seat] may take from (top only by default).
  List<int> takeableDiscards(int seat) =>
      discard.isEmpty ? const [] : [discard.length - 1];

  bool get spreadDiscards => false;

  /// Scores the hand. [winner] went out, or null if the stock ran out.
  void scoreHand(int? winner);

  /// True when the game is over after scoring a hand.
  bool get reachedTarget;

  bool get lowWins => false;

  String get scoreName => 'pts';

  // ---- Flow --------------------------------------------------------------

  void deal() {
    final deck = shuffledDeck(random);
    for (final h in hands) {
      h
        ..clear()
        ..addAll(deck.take(handSize));
      deck.removeRange(0, handSize);
    }
    discard
      ..clear()
      ..add(deck.removeLast());
    stock
      ..clear()
      ..addAll(deck);
    melds.clear();
    selected.clear();
    lastAction.fillRange(0, names.length, null);
    turn = (dealer + 1) % names.length;
    drawing = true;
    taken = mustUse = null;
    addLog('Hand ${handNumber + 1}: ${names[dealer]} deals.');
  }

  @override
  bool get isOver => finished;

  @override
  List<int> get awaiting => finished ? const [] : [turn];

  /// Whether [cards] are a meld [seat] may lay down now.
  bool canMeld(int seat, List<Card> cards) => StandardMelds.isMeld(cards);

  /// Whether [cards] may be added to meld [k].
  bool canLayOff(int seat, int k, List<Card> cards) =>
      StandardMelds.isMeld([...melds[k].cards, ...cards]);

  bool canDiscard(int seat, Card c) {
    if (mustUse != null) return false;
    if (c == taken && hands[seat].length + selected.length > 1) return false;
    return true;
  }

  /// Whether [c] could be used right away with [cards] in hand.
  bool usable(Card c, List<Card> cards) {
    for (final m in StandardMelds.findMelds([...cards, c])) {
      if (m.contains(c)) return true;
    }
    for (var k = 0; k < melds.length; k++) {
      if (StandardMelds.isMeld([...melds[k].cards, c])) return true;
    }
    return false;
  }

  @override
  List<MoveOption> moves(int seat) {
    if (finished || seat != turn) return const [];
    if (drawing) {
      return [
        if (stock.isNotEmpty) const MoveOption('draw', 'Draw', pile: 'stock'),
        for (final i in takeableDiscards(seat))
          MoveOption(
            'take:$i',
            i == discard.length - 1
                ? 'Take ${discard[i].label}'
                : 'Take ${discard.length - i} cards from ${discard[i].label}',
            pile: 'discard',
            index: spreadDiscards ? i : null,
          ),
      ];
    }
    final seen = <String>{};
    return [
      for (final c in sortBySuit(hands[seat], aceHigh: false))
        if (seen.add(c.code))
          MoveOption('sel:${c.code}', 'Select ${c.label}', card: c.code),
      for (var i = 0; i < selected.length; i++)
        MoveOption(
          'unsel:${selected[i].code}',
          'Put back ${selected[i].label}',
          pile: 'selection',
          index: i,
        ),
      if (_mayLay && canMeld(seat, selected))
        MoveOption('meld', 'Meld ${selected.length} cards'),
      for (var k = 0; k < melds.length; k++)
        if (_mayLay && canLayOff(seat, k, selected))
          MoveOption('layoff:$k', 'Add to meld', pile: 'meld$k'),
      if (selected.length == 1 && canDiscard(seat, selected.single))
        MoveOption('discard', 'Discard ${selected.single.label}', group: 'end'),
      if (selected.isNotEmpty)
        const MoveOption('clear', 'Clear', group: 'clear'),
      if (mustUse != null && _takenFrom != null && _canGiveBack(seat))
        const MoveOption('giveback', 'Put them back', group: 'clear'),
    ];
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final parts = moveId.split(':');
    switch (parts[0]) {
      case 'draw':
        hands[seat].add(stock.removeLast());
        drawing = false;
        lastAction[seat] = 'Drew';
      case 'take':
        final i = int.parse(parts[1]);
        final got = discard.sublist(i);
        _takenCards = got;
        discard.removeRange(i, discard.length);
        hands[seat].addAll(got);
        taken = got.first;
        if (got.length > 1) {
          mustUse = got.first;
          _takenFrom = i;
        }
        drawing = false;
        lastAction[seat] =
            'Took ${got.length == 1 ? got.first.label : '${got.length} cards'}';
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
      case 'giveback':
        // Changed your mind about digging into the pile: everything goes
        // back where it was and you draw instead.
        hands[seat].addAll(selected);
        selected.clear();
        final back = <Card>[];
        for (final c in _takenCards) {
          if (hands[seat].remove(c)) back.add(c);
        }
        discard.addAll(back);
        taken = mustUse = _takenFrom = null;
        drawing = true;
        lastAction[seat] = 'Put them back';
      case 'meld':
        final m = TableMeld(seat);
        for (final c in StandardMelds.ordered(selected)) {
          m.add(c, seat);
        }
        melds.add(m);
        _used();
        lastAction[seat] = 'Melded';
        addLog(
          '${names[seat]} melds ${[for (final c in m.cards) c.label].join(' ')}.',
        );
        _afterLay(seat);
      case 'layoff':
        final m = melds[int.parse(parts[1])];
        final all = StandardMelds.ordered([...m.cards, ...selected]);
        final owners = {
          for (var i = 0; i < m.cards.length; i++) m.cards[i]: m.by[i],
        };
        final added = selected.toList();
        m.cards.clear();
        m.by.clear();
        for (final c in all) {
          m.add(c, added.contains(c) ? seat : owners[c]!);
        }
        _used();
        lastAction[seat] = 'Laid off';
        addLog(
          '${names[seat]} lays off ${[for (final c in added) c.label].join(' ')}.',
        );
        _afterLay(seat);
      case 'discard':
        final c = selected.removeLast();
        discard.add(c);
        lastAction[seat] = 'Discarded ${c.label}';
        if (hands[seat].isEmpty) {
          _goOut(seat);
          return;
        }
        _nextTurn();
    }
  }

  /// Something is selected, and it includes the card that must be used
  /// first, if there is one.
  bool get _mayLay =>
      selected.isNotEmpty && (mustUse == null || selected.contains(mustUse));

  bool _canGiveBack(int seat) {
    final pool = [...hands[seat], ...selected];
    return _takenCards.every(pool.remove);
  }

  void _used() {
    if (mustUse != null && selected.contains(mustUse)) {
      mustUse = null;
      _takenFrom = null;
    }
    selected.clear();
  }

  void _afterLay(int seat) {
    if (hands[seat].isEmpty) _goOut(seat);
  }

  void _nextTurn() {
    taken = null;
    mustUse = null;
    _takenFrom = null;
    if (stock.isEmpty) {
      addLog('The stock is empty. The hand ends.');
      _endHand(null);
      return;
    }
    turn = (turn + 1) % names.length;
    drawing = true;
  }

  void _goOut(int seat) {
    addLog('${names[seat]} goes out!');
    _endHand(seat);
  }

  void _endHand(int? winner) {
    scoreHand(winner);
    handNumber++;
    if (reachedTarget || handNumber >= maxHands) {
      finished = true;
      final best = lowWins ? score.reduce(min) : score.reduce(max);
      addLog('${names[score.indexOf(best)]} wins with $best.');
      return;
    }
    dealer = (dealer + 1) % names.length;
    deal();
  }

  @override
  List<int> get placements => CardGame.rankByScore(score, lowWins: lowWins);

  String statusFor(int seat) {
    if (finished) {
      final best = lowWins ? score.reduce(min) : score.reduce(max);
      return seat >= 0 && score[seat] == best
          ? 'You win with $best!'
          : '${names[score.indexOf(best)]} wins with $best.';
    }
    if (seat != turn) return 'Waiting for ${names[turn]}.';
    if (drawing) {
      return spreadDiscards
          ? 'Draw from the stock, or take from the discard pile (any card and everything above it).'
          : 'Draw from the stock or take the top discard.';
    }
    if (mustUse != null) {
      return 'Meld or lay off ${mustUse!.label} before you discard.';
    }
    if (selected.isEmpty) {
      return 'Tap cards to meld or lay off, or one card to discard.';
    }
    final ok = canMeld(seat, selected);
    final lay = [
      for (var k = 0; k < melds.length; k++)
        if (canLayOff(seat, k, selected)) k,
    ];
    if (ok) return 'Meld these cards, or keep picking.';
    if (lay.isNotEmpty) return 'Tap a highlighted meld to add these cards.';
    return selected.length == 1
        ? 'Discard it, or pick more cards.'
        : 'Not a meld yet.';
  }

  String seatDetail(int seat) {
    final mine = melds.where((m) => m.owner == seat).length;
    return '$mine meld${mine == 1 ? '' : 's'}\n${score[seat]} $scoreName';
  }

  @override
  TableView view(int seat) {
    final slots = max(meldSlots, melds.length);
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var i = 0; i < names.length; i++)
          SeatView(
            seat: i,
            name: names[i],
            handCount: hands[i].length + (i == turn ? selected.length : 0),
            detail: seatDetail(i),
            toAct: i == turn && !finished,
            lastAction: lastAction[i],
          ),
      ],
      hand: seat >= 0 ? sortBySuit(hands[seat], aceHigh: false) : const [],
      piles: [
        PileView(
          id: 'stock',
          label: 'Stock',
          count: stock.length,
          cards: [if (stock.isNotEmpty) const CardSlot(null)],
        ),
        PileView(
          id: 'discard',
          label: 'Discards',
          count: discard.length,
          layout: spreadDiscards ? PileLayout.fan : PileLayout.stack,
          capacity: spreadDiscards ? 8 : null,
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
        for (var k = 0; k < slots; k++)
          PileView(
            id: 'meld$k',
            label: k < melds.length ? names[melds[k].owner] : '',
            layout: PileLayout.fan,
            capacity: 5,
            cards: [
              if (k < melds.length)
                for (final c in melds[k].cards) CardSlot(c),
            ],
          ),
      ],
      moves: moves(seat),
      status: statusFor(seat),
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
      extra: {
        'drawing': drawing,
        'selected': [for (final c in selected) c.code],
        'melds': [
          for (final m in melds) [for (final c in m.cards) c.code],
        ],
        'discard': [for (final c in discard) c.code],
        'taken': taken?.code,
        'mustUse': mustUse?.code,
        'spread': spreadDiscards,
      },
    );
  }
}

/// Basic Rummy for 2 to 6 players. Ten cards each with two players, seven
/// with three or four, six with five or six. Draw, meld, lay off, discard;
/// the first to get rid of every card scores the value of everyone else's
/// hand (Aces 1, faces 10). First to [target] wins.
class Rummy extends RummyGame {
  final int target;

  Rummy(super.names, {super.random, this.target = 100}) {
    if (names.length < 2 || names.length > 6) {
      throw ArgumentError('Rummy needs 2 to 6 players');
    }
    dealer = names.length - 1;
    deal();
  }

  @override
  String get gameId => 'rummy';

  @override
  int get handSize => switch (names.length) {
    2 => 10,
    3 || 4 => 7,
    _ => 6,
  };

  static int value(Card c) => min(c.rank, 10);

  @override
  void scoreHand(int? winner) {
    final row = List.filled(names.length, '0');
    if (winner != null) {
      var won = 0;
      for (var s = 0; s < names.length; s++) {
        won += [
          ...hands[s],
          if (s == turn) ...selected,
        ].fold(0, (n, c) => n + value(c));
      }
      score[winner] += won;
      row[winner] = '+$won';
      addLog('${names[winner]} scores $won.');
    }
    history.add(row);
  }

  @override
  bool get reachedTarget => score.any((s) => s >= target);
}

/// Rummy 500 for 2 to 6 players (7 cards each, 13 with two). You may take
/// any card from the spread discard pile along with every card above it,
/// but must meld or lay off that card at once. At the end of a hand
/// everyone scores the cards they melded and loses the cards left in their
/// hand: Aces 15, tens and faces 10, others 5. First to [target] wins.
class Rummy500 extends RummyGame {
  final int target;

  Rummy500(super.names, {super.random, this.target = 500}) {
    if (names.length < 2 || names.length > 6) {
      throw ArgumentError('Rummy 500 needs 2 to 6 players');
    }
    dealer = names.length - 1;
    deal();
  }

  @override
  String get gameId => 'rummy-500';

  @override
  int get handSize => names.length == 2 ? 13 : 7;

  @override
  bool get spreadDiscards => true;

  static int value(Card c) => c.rank == 1 ? 15 : (c.rank >= 10 ? 10 : 5);

  @override
  List<int> takeableDiscards(int seat) => [
    for (var i = discard.length - 1; i >= 0; i--)
      if (i == discard.length - 1 ||
          usable(discard[i], [...hands[seat], ...discard.sublist(i + 1)]))
        i,
  ];

  @override
  void scoreHand(int? winner) {
    final row = <String>[];
    for (var s = 0; s < names.length; s++) {
      var pts = 0;
      for (final m in melds) {
        for (var i = 0; i < m.cards.length; i++) {
          if (m.by[i] == s) pts += value(m.cards[i]);
        }
      }
      for (final c in [...hands[s], if (s == turn) ...selected]) {
        pts -= value(c);
      }
      score[s] += pts;
      row.add(pts >= 0 ? '+$pts' : '$pts');
    }
    history.add(row);
  }

  @override
  bool get reachedTarget => score.any((s) => s >= target);
}

/// Plays any [RummyGame] one tap at a time: picks up a discard it can use,
/// lays down the biggest meld it holds, lays off what it can, then throws
/// its highest card that isn't close to a meld.
class RummyBot extends Bot {
  final BotLevel level;
  const RummyBot([this.level = BotLevel.normal]);

  static List<Card> codes(Object? l) => [
    for (final c in l as List) Card.parse(c as String),
  ];

  @override
  String choose(TableView view, Random rng) {
    final moves = view.moves;
    final ids = moves.map((m) => m.id).toSet();
    final x = view.extra;
    final hand = view.hand;
    final melds = [for (final m in x['melds'] as List) codes(m)];
    if (x['drawing'] == true) {
      final discard = codes(x['discard']);
      final takes = [
        for (final m in moves)
          if (m.id.startsWith('take:')) int.parse(m.id.substring(5)),
      ]..sort((a, b) => b - a);
      for (final i in takes) {
        final c = discard[i];
        final pool = [...hand, ...discard.sublist(i + 1)];
        final fits =
            StandardMelds.findMelds([...pool, c]).any((m) => m.contains(c)) ||
            melds.any((m) => StandardMelds.isMeld([...m, c]));
        if (fits && (discard.length - i <= 6 || level == BotLevel.hard)) {
          return 'take:$i';
        }
      }
      return ids.contains('draw') ? 'draw' : moves.first.id;
    }
    if (level == BotLevel.easy &&
        rng.nextDouble() < 0.15 &&
        ids.contains('clear')) {
      return 'clear';
    }
    final selected = codes(x['selected']);
    final all = sortBySuit([...hand, ...selected]);
    final mustUse = x['mustUse'] == null
        ? null
        : Card.parse(x['mustUse'] as String);

    // What to lay down: a meld from hand, else a lay-off.
    List<Card>? plan;
    int? layoff;
    final found = StandardMelds.findMelds(all);
    if (mustUse != null) {
      plan = found.where((m) => m.contains(mustUse)).firstOrNull;
      if (plan == null) {
        for (var k = 0; k < melds.length; k++) {
          if (StandardMelds.isMeld([...melds[k], mustUse])) {
            plan = [mustUse];
            layoff = k;
            break;
          }
        }
      }
    }
    // Keep one card to discard unless the meld goes out.
    if (plan == null && found.isNotEmpty) {
      plan = found.first;
    }
    if (plan == null) {
      outer:
      for (final c in all) {
        for (var k = 0; k < melds.length; k++) {
          if (StandardMelds.isMeld([...melds[k], c])) {
            plan = [c];
            layoff = k;
            break outer;
          }
        }
      }
    }
    if (plan != null) {
      final step = _towards(selected, plan);
      if (step != null) return step;
      if (layoff != null && ids.contains('layoff:$layoff')) {
        return 'layoff:$layoff';
      }
      if (ids.contains('meld')) return 'meld';
      final lay = ids.where((i) => i.startsWith('layoff:'));
      if (lay.isNotEmpty) return lay.first;
    }
    // Discard.
    final taken = x['taken'] == null ? null : Card.parse(x['taken'] as String);
    final pick = _discard(all, taken, melds);
    if (selected.length == 1 &&
        selected.single == pick &&
        ids.contains('discard')) {
      return 'discard';
    }
    if (selected.isNotEmpty) return 'unsel:${selected.first.code}';
    if (ids.contains('sel:${pick.code}')) return 'sel:${pick.code}';
    return moves.firstWhere((m) => m.id.startsWith('sel:')).id;
  }

  /// The next select/unselect to make [selected] equal [plan].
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

  static Card _discard(List<Card> all, Card? taken, List<List<Card>> melds) {
    double keep(Card c) {
      var k = 0.0;
      for (final o in all) {
        if (identical(o, c) || o == c) continue;
        if (o.rank == c.rank) k += 3;
        if (o.suit == c.suit && (o.rank - c.rank).abs() <= 2) k += 2;
      }
      return k - min(c.rank, 10) / 4;
    }

    final options = all.where((c) => c != taken || all.length == 1).toList();
    // Ties break by card so the choice doesn't depend on hand order.
    options.sort((a, b) {
      final k = keep(a).compareTo(keep(b));
      return k != 0 ? k : b.id - a.id;
    });
    return options.first;
  }
}
