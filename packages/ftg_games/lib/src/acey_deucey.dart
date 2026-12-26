import 'dart:math';

import 'package:ftg_core/ftg_core.dart';

/// Acey Deucey (In-Between), played for chips against a shared pot.
///
/// Everyone starts with [startingChips] and puts [ante] in the pot. On your
/// turn two cards are turned face up, the posts. Bet up to the pot (and
/// your chips) that the next card falls strictly between them, or pass.
/// Between: take your bet from the pot. Outside: pay your bet into the pot.
/// On a post: pay double. Aces are high. When no card can fall between the
/// posts (a pair, or two cards in a row) you can only pass. When the pot is
/// empty, everyone antes again. A player who can't ante sits out.
///
/// The game lasts [turnsEach] turns for each player; most chips wins.
class AceyDeucey extends CardGame {
  static const startingChips = 100;
  static const ante = 5;
  static const betSizes = [5, 10, 25, 50];

  final int turnsEach;
  final List<int> chips;
  final List<Card> deck = [];
  final List<Card> discards = [];
  final List<String?> lastAction;

  /// Turns taken so far, across all players.
  int turnsTaken = 0;
  int pot = 0;
  int turn;

  /// The current player's posts, low then high.
  late Card low, high;

  /// The last finished turn: low post, third card, high post.
  List<Card>? last;
  String? lastPlayer;

  AceyDeucey(super.names, {super.random, this.turnsEach = 5})
    : chips = List.filled(names.length, startingChips),
      lastAction = List.filled(names.length, null),
      turn = 0 {
    if (names.length < 2 || names.length > 7) {
      throw ArgumentError('Acey Deucey needs 2 to 7 players');
    }
    deck.addAll(shuffledDeck(random));
    turn = random.nextInt(names.length);
    _anteUp();
    _dealPosts();
    addLog('Everyone antes $ante. ${names[turn]} goes first.');
  }

  @override
  String get gameId => 'acey-deucey';

  /// Aces high: 2 to 14.
  static int value(Card c) => c.aceHigh;

  /// How many ranks lie strictly between the posts.
  int get spread => max(0, value(high) - value(low) - 1);

  bool _playing(int seat) => chips[seat] > 0;

  @override
  bool get isOver =>
      turnsTaken >= turnsEach * names.length ||
      names.indexed.where((e) => _playing(e.$1)).length < 2;

  @override
  List<int> get awaiting => isOver ? const [] : [turn];

  /// The bets [seat] may make now: up to the pot and their chips.
  List<int> get bets {
    if (spread == 0) return const [];
    final most = min(pot, chips[turn]);
    return {
      for (final b in betSizes)
        if (b <= most) b,
      if (most > 0) most,
    }.toList()..sort();
  }

  @override
  List<MoveOption> moves(int seat) {
    if (isOver || seat != turn) return const [];
    final most = min(pot, chips[turn]);
    return [
      for (final b in bets)
        MoveOption(
          'bet:$b',
          b == pot && b == most
              ? 'Bet the pot ($b)'
              : b == most && b > betSizes.last
              ? 'Bet $b (all you can)'
              : 'Bet $b',
          group: 'bet',
        ),
      MoveOption('pass', spread == 0 ? 'Nothing fits between: pass' : 'Pass'),
    ];
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final name = names[seat];
    if (moveId == 'pass') {
      lastAction[seat] = 'Passed';
      addLog('$name passed on ${low.label} and ${high.label}.');
      last = [low, high];
      discards.addAll([low, high]);
    } else {
      final bet = int.parse(moveId.split(':')[1]);
      final third = _draw();
      final v = value(third);
      int change;
      if (v > value(low) && v < value(high)) {
        change = bet;
        lastAction[seat] = 'Won $bet';
        addLog('$name bet $bet and turned ${third.label}: won $bet.');
      } else if (v == value(low) || v == value(high)) {
        change = -min(2 * bet, chips[seat]);
        lastAction[seat] = 'Hit the post: lost ${-change}';
        addLog(
          '$name bet $bet and hit the post with ${third.label}: '
          'lost ${-change}.',
        );
      } else {
        change = -bet;
        lastAction[seat] = 'Lost $bet';
        addLog('$name bet $bet and turned ${third.label}: lost $bet.');
      }
      chips[seat] += change;
      pot -= change;
      last = [low, third, high];
      discards.addAll([low, third, high]);
    }
    lastPlayer = name;
    turnsTaken++;
    if (isOver) {
      addLog('Game over.');
      return;
    }
    _next();
  }

  void _next() {
    if (pot <= 0) {
      _anteUp();
      addLog('The pot is empty: everyone antes $ante again.');
      if (isOver) return;
    }
    do {
      turn = (turn + 1) % names.length;
    } while (!_playing(turn));
    _dealPosts();
  }

  void _anteUp() {
    for (var i = 0; i < names.length; i++) {
      if (chips[i] >= ante) {
        chips[i] -= ante;
        pot += ante;
      } else if (chips[i] > 0) {
        // Not enough for the ante: sit out with what's left.
        pot += chips[i];
        chips[i] = 0;
        addLog('${names[i]} can\'t cover the ante and sits out.');
      }
    }
  }

  Card _draw() {
    if (deck.isEmpty) {
      deck.addAll(discards..shuffle(random));
      discards.clear();
      addLog('The discards were shuffled back in.');
    }
    return deck.removeLast();
  }

  void _dealPosts() {
    final a = _draw(), b = _draw();
    if (value(a) <= value(b)) {
      low = a;
      high = b;
    } else {
      low = b;
      high = a;
    }
  }

  @override
  List<int> get placements => CardGame.rankByScore(chips);

  @override
  TableView view(int seat) {
    final ms = moves(seat);
    final left = turnsEach * names.length - turnsTaken;
    String status;
    if (isOver) {
      final best = chips.reduce(max);
      final winners = [
        for (var i = 0; i < names.length; i++)
          if (chips[i] == best) i,
      ];
      status = winners.contains(seat)
          ? (winners.length > 1 ? 'You tie for the most chips!' : 'You win!')
          : '${names[winners.first]} wins with $best chips.';
    } else if (seat == turn) {
      status = spread == 0
          ? 'No card can fall between ${low.label} and ${high.label}. Pass.'
          : 'Will the next card fall between ${low.label} and ${high.label}? '
                'Pot $pot.';
    } else {
      status = 'Waiting for ${names[turn]}. Pot $pot.';
    }
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var i = 0; i < names.length; i++)
          SeatView(
            seat: i,
            name: names[i],
            handCount: 0,
            detail: chips[i] > 0 ? '${chips[i]} chips' : 'Out',
            toAct: !isOver && i == turn,
            lastAction: lastAction[i],
          ),
      ],
      piles: [
        PileView(
          id: 'deck',
          label: 'Deck',
          cards: [if (deck.isNotEmpty) const CardSlot.hidden()],
          count: deck.length,
        ),
        PileView(
          id: 'posts',
          label: isOver ? 'Posts' : '${names[turn]}\'s posts · Pot $pot',
          layout: PileLayout.row,
          capacity: 3,
          cards: isOver
              ? const []
              : [CardSlot(low), const CardSlot.hidden(), CardSlot(high)],
        ),
        PileView(
          id: 'last',
          label: lastPlayer == null ? 'Last turn' : '$lastPlayer\'s turn',
          layout: PileLayout.row,
          capacity: 3,
          cards: [for (final c in last ?? const <Card>[]) CardSlot(c)],
        ),
      ],
      moves: ms,
      status: status,
      log: events,
      scores: [
        ['Player', 'Chips'],
        for (var i = 0; i < names.length; i++) [names[i], '${chips[i]}'],
      ],
      over: isOver,
      extra: {
        'pot': pot,
        'turnsLeft': left,
        if (!isOver) 'low': low.code,
        if (!isOver) 'high': high.code,
      },
    );
  }
}

/// Bets by the width of the gap between the posts: big on a wide gap,
/// small on a middling one, nothing on a narrow one. Easy bets more loosely.
class AceyDeuceyBot extends Bot {
  final BotLevel level;
  const AceyDeuceyBot([this.level = BotLevel.normal]);

  @override
  String choose(TableView view, Random rng) {
    final bets = [
      for (final m in view.moves)
        if (m.id.startsWith('bet:')) int.parse(m.id.substring(4)),
    ];
    if (bets.isEmpty) return 'pass';
    final low = Card.parse(view.extra['low'] as String);
    final high = Card.parse(view.extra['high'] as String);
    final spread = AceyDeucey.value(high) - AceyDeucey.value(low) - 1;
    // Chance the next card falls between, ignoring cards already seen.
    final win = spread * 4 / 50;
    final loose = level == BotLevel.easy ? 0.15 : 0.0;
    final strict = level == BotLevel.hard ? 0.05 : 0.0;
    int pick(double share) {
      final most = bets.last;
      final want = (most * share).round();
      return bets.lastWhere((b) => b <= max(want, bets.first));
    }

    if (win >= 0.62 - loose + strict) return 'bet:${pick(1)}';
    if (win >= 0.52 - loose + strict) return 'bet:${pick(0.4)}';
    if (win >= 0.42 - loose + strict) return 'bet:${bets.first}';
    return 'pass';
  }
}
