import 'dart:math';

import 'package:card_table_engine/card_table_engine.dart' as cte;
import 'package:ftg_core/ftg_core.dart';

import 'play_style.dart';
import 'poker_brain.dart';

/// No-limit Texas Hold'em, played as a sit-and-go: everyone starts with the
/// same stack, blinds double every [blindLevelHands] hands, and the game
/// ends when one player has every chip (or after [maxHands]).
///
/// The betting rules, side pots, showdown and hand evaluator come from the
/// open-source `card_table_engine` package (MIT); this class adapts it to
/// the Folding Table [CardGame] interface.
class TexasHoldem extends CardGame {
  final int startingChips;
  final int blindLevelHands;
  final int maxHands;
  late cte.TexasHoldemTable table;
  int smallBlind;

  /// Seats in the order they were knocked out.
  final List<int> busted = [];
  final List<String?> lastAction;
  cte.HandOutcome? lastOutcome;
  int handsPlayed = 0;

  /// Between hands: the last hand's showdown stays on the table until
  /// every player still in the game presses "Next hand".
  bool betweenHands = false;
  final List<bool> _ready;

  /// The last hand's final board, the cards each player showed (none when
  /// everyone else folded), and who won, shown between hands.
  List<Card> lastBoard = [];
  Map<int, List<Card>> lastShown = {};
  List<({int seat, int chips, String how})> lastWins = [];

  TexasHoldem(
    super.names, {
    super.random,
    this.startingChips = 1000,
    this.smallBlind = 10,
    this.blindLevelHands = 10,
    this.maxHands = 200,
  }) : lastAction = List.filled(names.length, null),
       _ready = List.filled(names.length, false) {
    if (names.length < 2 || names.length > 9) {
      throw ArgumentError("Texas Hold'em needs 2 to 9 players");
    }
    table = _newTable([
      for (var i = 0; i < names.length; i++) cte.TexasSeat('$i', startingChips),
    ]);
    _startHand();
  }

  cte.TexasHoldemTable _newTable(List<cte.TexasSeat> seats) =>
      cte.TexasHoldemTable(
        seats: seats,
        smallBlind: smallBlind,
        bigBlind: smallBlind * 2,
        random: random,
      );

  int get bigBlind => smallBlind * 2;

  @override
  String get gameId => 'texas-holdem';

  static Card fromCte(cte.PlayingCard c) =>
      Card(c.rank == 14 ? 1 : c.rank, switch (c.suit) {
        cte.Suit.hearts => Suit.hearts,
        cte.Suit.diamonds => Suit.diamonds,
        cte.Suit.clubs => Suit.clubs,
        cte.Suit.spades => Suit.spades,
      });

  static cte.PlayingCard toCte(Card c) => cte.PlayingCard(
    value: cte.PlayingCard.values[c.aceHigh - 2],
    suit: switch (c.suit) {
      Suit.hearts => cte.Suit.hearts,
      Suit.diamonds => cte.Suit.diamonds,
      Suit.clubs => cte.Suit.clubs,
      Suit.spades => cte.Suit.spades,
    },
  );

  List<int> get withChips => [
    for (var i = 0; i < names.length; i++)
      if (table.seats[i].chips > 0) i,
  ];

  @override
  bool get isOver =>
      table.outcome != null &&
      (withChips.length <= 1 || handsPlayed >= maxHands);

  void _startHand() {
    if (handsPlayed > 0 && handsPlayed % blindLevelHands == 0) {
      smallBlind *= 2;
      final old = table;
      table = _newTable(old.seats)..dealerIndex = old.dealerIndex;
      addLog('Blinds are now $smallBlind/$bigBlind.');
    }
    betweenHands = false;
    lastShown = {};
    lastBoard = [];
    table.deck = cte.Deck.shuffled(random: random);
    table.startHand(deck: table.deck);
    lastAction.fillRange(0, names.length, null);
    addLog(
      'Hand ${handsPlayed + 1}. ${names[table.dealerIndex]} has the button.',
    );
    // Blinds can put everyone all-in, in which case the hand plays itself.
    if (table.outcome != null) _finishHand();
  }

  @override
  List<int> get awaiting {
    if (isOver) return const [];
    if (betweenHands) {
      return [
        for (final s in withChips)
          if (!_ready[s]) s,
      ];
    }
    if (table.outcome != null) return const [];
    final s = table.currentSeat;
    return s == null ? const [] : [int.parse(s.id)];
  }

  @override
  List<MoveOption> moves(int seat) {
    if (!awaiting.contains(seat)) return const [];
    if (betweenHands) return const [MoveOption('next', 'Next hand')];
    final id = '$seat';
    final s = table.seat(id);
    final owe = table.toCall(id);
    final room = s.chips - owe;
    final potAfterCall = table.pot + owe;
    final sizes = <int>{
      bigBlind,
      potAfterCall ~/ 2,
      potAfterCall,
      potAfterCall * 2,
    }.where((b) => b >= bigBlind && b < room).toList()..sort();
    return [
      if (owe > 0) const MoveOption('fold', 'Fold'),
      owe == 0
          ? const MoveOption('call', 'Check')
          : MoveOption(
              'call',
              owe >= s.chips ? 'Call all-in ($owe)' : 'Call $owe',
            ),
      for (final b in sizes)
        MoveOption(
          'raise:$b',
          '${table.currentBet == 0 ? 'Bet' : 'Raise'} $b',
          group: 'raise',
        ),
      if (room > 0) MoveOption('allin', 'All-in (${s.chips})', group: 'raise'),
    ];
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    if (moveId == 'next') {
      _ready[seat] = true;
      if (awaiting.isEmpty) _startHand();
      return;
    }
    final id = '$seat';
    final name = names[seat];
    final owe = table.toCall(id);
    if (moveId == 'fold') {
      table.fold(id);
      lastAction[seat] = 'Fold';
    } else if (moveId == 'call') {
      table.call(id);
      lastAction[seat] = owe == 0 ? 'Check' : 'Call $owe';
    } else if (moveId == 'allin') {
      table.allIn(id);
      lastAction[seat] = 'All-in';
    } else {
      final by = int.parse(moveId.split(':')[1]);
      table.raise(id, by);
      lastAction[seat] = owe == 0 ? 'Bet $by' : 'Raise $by';
    }
    addLog('$name: ${lastAction[seat]}.');
    if (table.outcome != null) _finishHand();
  }

  void _finishHand() {
    final o = table.outcome!;
    lastOutcome = o;
    lastBoard = [
      for (final c in table.fullBoard.take(table.revealedCount)) fromCte(c),
    ];
    lastShown = o.byFold
        ? {}
        : {
            for (final id in o.hands.keys)
              int.parse(id): [for (final c in table.seat(id).hole) fromCte(c)],
          };
    lastWins = [];
    for (final e in o.payouts.entries) {
      if (e.value <= 0) continue;
      final i = int.parse(e.key);
      final how = o.byFold
          ? ''
          : ' with ${o.hands[e.key]?.rank.label ?? 'the best hand'}';
      addLog('${names[i]} wins ${e.value}$how.');
      lastWins.add((seat: i, chips: e.value, how: how));
    }
    handsPlayed++;
    for (var i = 0; i < names.length; i++) {
      if (table.seats[i].chips == 0 && !busted.contains(i)) {
        busted.add(i);
        addLog('${names[i]} is out of chips.');
      }
    }
    if (isOver) return;
    // Hold the showdown on the table until everyone still playing is ready.
    betweenHands = true;
    _ready.fillRange(0, names.length, false);
  }

  @override
  List<int> get placements {
    final chips = [for (final s in table.seats) s.chips];
    // Survivors by chips, then the busted in reverse order of busting.
    final score = [
      for (var i = 0; i < names.length; i++)
        chips[i] > 0 ? 1000000 + chips[i] : busted.indexOf(i),
    ];
    return CardGame.rankByScore(score);
  }

  @override
  TableView view(int seat) {
    final t = table;
    final me = seat >= 0 ? t.seats[seat] : null;
    final hole = me == null ? <Card>[] : [for (final c in me.hole) fromCte(c)];
    String status;
    if (isOver) {
      final w = placements.indexOf(0);
      status = w == seat ? 'You win the table!' : '${names[w]} wins the table.';
    } else if (betweenHands) {
      final lastResult = [
        for (final w in lastWins)
          w.seat == seat
              ? 'You win ${w.chips}${w.how}.'
              : '${names[w.seat]} wins ${w.chips}${w.how}.',
      ].join(' ');
      final waiting = awaiting;
      status = waiting.contains(seat) || waiting.isEmpty
          ? lastResult
          : '$lastResult Waiting for ${names[waiting.first]}.';
    } else if (awaiting.contains(seat)) {
      final owe = t.toCall('$seat');
      status = owe == 0 ? 'Check or bet.' : '$owe to call.';
    } else if (me != null && me.chips == 0 && !me.inHand) {
      status = 'You are out of chips. Watching.';
    } else if (me != null && me.folded) {
      status = 'You folded. Waiting for the next hand.';
    } else {
      final cur = t.currentSeat;
      status = cur == null ? '' : 'Waiting for ${names[int.parse(cur.id)]}.';
    }
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var i = 0; i < names.length; i++)
          SeatView(
            seat: i,
            name: names[i] + (i == t.dealerIndex ? ' (D)' : ''),
            handCount: t.seats[i].inHand ? 2 : 0,
            // Chips on the first line, this hand's state on the second, so
            // the text wraps the same way whatever happens.
            detail:
                '${t.seats[i].chips} chips\n${[if (t.seats[i].streetBet > 0) 'bet ${t.seats[i].streetBet}', if (t.seats[i].folded) 'folded', if (t.seats[i].isAllIn) 'all-in'].join(' · ')}'
                    .trimRight(),
            toAct: awaiting.contains(i),
            lastAction: betweenHands && _ready[i] ? 'Ready' : lastAction[i],
          ),
      ],
      hand: hole,
      piles: [
        PileView(
          id: 'board',
          label: betweenHands || isOver
              ? 'Board · pot ${lastOutcome?.payouts.values.fold(0, (a, b) => a + b) ?? 0}'
              : 'Board · pot ${t.pot}',
          layout: PileLayout.row,
          capacity: 5,
          cards: [
            for (final c
                in betweenHands || isOver ? lastBoard : t.board.map(fromCte))
              CardSlot(c),
          ],
        ),
        // The showdown, until the next hand is dealt.
        for (final e in lastShown.entries)
          PileView(
            id: 'shown${e.key}',
            label: '${e.key == seat ? 'You' : names[e.key]} showed',
            owner: e.key,
            layout: PileLayout.row,
            capacity: 2,
            cards: [for (final c in e.value) CardSlot(c)],
          ),
      ],
      moves: moves(seat),
      status: status,
      log: events,
      scores: [
        ['Player', 'Chips'],
        for (var i = 0; i < names.length; i++)
          [names[i], '${t.seats[i].chips}'],
      ],
      over: isOver,
      // Room in every seat for the cards shown at a showdown.
      seatPileCards: 2,
      extra: {
        'hole': [for (final c in hole) c.code],
        'board': [for (final c in t.board) fromCte(c).code],
        'pot': t.pot,
        'toCall': seat >= 0 ? t.toCall('$seat') : 0,
        'chips': me?.chips ?? 0,
        'bigBlind': bigBlind,
        'opponents': t.seats.where((s) => s.inHand && s != me).length,
      },
    );
  }
}

/// A computer player for Texas Hold'em. Its hand strength comes from
/// `card_table_engine`'s Monte Carlo evaluator; how it bets comes from its
/// [PlayStyle] and level (see [PokerBrain]).
class TexasHoldemBot extends Bot {
  final BotLevel level;

  /// This player's style. When null it takes the built-in style for its
  /// seat, so each computer player at a table plays differently.
  final PlayStyle? style;

  const TexasHoldemBot([this.level = BotLevel.normal, this.style]);

  @override
  String choose(TableView view, Random rng) {
    // Between hands: a computer player is always ready for the next one.
    if (view.moves.any((m) => m.id == 'next')) return 'next';
    final x = view.extra;
    final brain = PokerBrain(level, rng);
    final board = [
      for (final c in x['board'] as List)
        TexasHoldem.toCte(Card.parse(c as String)),
    ];
    final opponents = x['opponents'] as int;
    final d = brain.decide(
      PokerSpot(
        equity: brain.estimateEquity(
          [
            for (final c in x['hole'] as List)
              TexasHoldem.toCte(Card.parse(c as String)),
          ],
          board,
          opponents,
        ),
        boardCards: board.length,
        toCall: x['toCall'] as int,
        pot: x['pot'] as int,
        chips: x['chips'] as int,
        opponents: opponents,
        bigBlind: x['bigBlind'] as int,
      ),
      style ?? PlayStyleBook.builtIn.forSeat(view.you),
    );
    final ids = view.moves.map((m) => m.id).toSet();
    switch (d.action) {
      case PokerAction.fold:
        return ids.contains('fold') ? 'fold' : 'call';
      case PokerAction.call:
        return 'call';
      case PokerAction.raise:
        if (d.allIn && ids.contains('allin')) return 'allin';
        final raises = [
          for (final m in view.moves)
            if (m.id.startsWith('raise:')) int.parse(m.id.substring(6)),
        ];
        if (raises.isEmpty) return ids.contains('allin') ? 'allin' : 'call';
        raises.sort((a, b) => (a - d.raiseBy).abs() - (b - d.raiseBy).abs());
        return 'raise:${raises.first}';
    }
  }
}
