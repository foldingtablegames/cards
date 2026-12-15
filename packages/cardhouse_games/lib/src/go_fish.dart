import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

/// Go Fish.
///
/// Deal 7 each with two or three players, 5 with more. On your turn ask
/// another player for a rank you hold. If they have any, they hand them all
/// over and you go again. If not, "go fish": draw one. If you draw the rank
/// you asked for, you go again; otherwise the turn passes. Four of a rank
/// make a book and are laid down. A player with no cards draws one on their
/// turn, and sits out once the stock is empty. Most books wins.
class GoFish extends CardGame {
  final List<List<Card>> hands;
  final List<List<int>> books;
  final List<Card> stock;
  int turn;
  final List<String?> lastAction;

  GoFish(super.names, {super.random})
    : hands = List.generate(names.length, (_) => <Card>[]),
      books = List.generate(names.length, (_) => <int>[]),
      stock = [],
      turn = 0,
      lastAction = List.filled(names.length, null) {
    if (names.length < 2 || names.length > 6) {
      throw ArgumentError('Go Fish needs 2 to 6 players');
    }
    stock.addAll(shuffledDeck(random));
    final deal = names.length <= 3 ? 7 : 5;
    for (var i = 0; i < deal; i++) {
      for (final h in hands) {
        h.add(stock.removeLast());
      }
    }
    for (var i = 0; i < names.length; i++) {
      _layBooks(i);
    }
    turn = random.nextInt(names.length);
    _settleTurn();
  }

  @override
  String get gameId => 'go-fish';

  int get bookCount => books.fold(0, (n, b) => n + b.length);

  @override
  bool get isOver => bookCount == 13;

  @override
  List<int> get awaiting => isOver ? const [] : [turn];

  @override
  List<MoveOption> moves(int seat) {
    if (isOver || seat != turn) return const [];
    if (hands[seat].isEmpty) {
      return [const MoveOption('draw', 'Draw a card', pile: 'stock')];
    }
    final ranks = {for (final c in hands[seat]) c.rank}.toList()..sort();
    return [
      for (final r in ranks)
        for (var o = 0; o < names.length; o++)
          if (o != seat && hands[o].isNotEmpty)
            MoveOption(
              'ask:$o:$r',
              'Ask ${names[o]} for ${Card.rankWord(r, plural: true).toLowerCase()}',
              card: hands[seat].firstWhere((c) => c.rank == r).code,
            ),
    ];
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final me = names[seat];
    if (moveId == 'draw') {
      hands[seat].add(stock.removeLast());
      lastAction[seat] = 'Drew a card';
      addLog('$me had no cards and drew one.');
      _layBooks(seat);
      _settleTurn();
      return;
    }
    final parts = moveId.split(':');
    final target = int.parse(parts[1]);
    final rank = int.parse(parts[2]);
    final word = Card.rankWord(rank, plural: true).toLowerCase();
    final given = hands[target].where((c) => c.rank == rank).toList();
    lastAction[seat] = 'Asked ${names[target]} for $word';
    if (given.isNotEmpty) {
      hands[target].removeWhere((c) => c.rank == rank);
      hands[seat].addAll(given);
      addLog('$me asked ${names[target]} for $word and got ${given.length}.');
      _layBooks(seat);
      // Same player goes again.
    } else {
      addLog('$me asked ${names[target]} for $word. Go fish!');
      if (stock.isNotEmpty) {
        final c = stock.removeLast();
        hands[seat].add(c);
        _layBooks(seat);
        if (c.rank == rank) {
          addLog(
            '$me fished the ${Card.rankWord(rank).toLowerCase()} they wanted and goes again.',
          );
        } else {
          turn = (turn + 1) % names.length;
        }
      } else {
        turn = (turn + 1) % names.length;
      }
    }
    _settleTurn();
  }

  void _layBooks(int seat) {
    final h = hands[seat];
    for (var r = 1; r <= 13; r++) {
      if (h.where((c) => c.rank == r).length == 4) {
        h.removeWhere((c) => c.rank == r);
        books[seat].add(r);
        addLog(
          '${names[seat]} made a book of ${Card.rankWord(r, plural: true).toLowerCase()}.',
        );
      }
    }
  }

  /// Skips players who can neither ask nor draw.
  void _settleTurn() {
    if (isOver) return;
    for (var i = 0; i < names.length; i++) {
      final p = turn;
      final canAct = hands[p].isNotEmpty
          ? List.generate(
              names.length,
              (o) => o,
            ).any((o) => o != p && hands[o].isNotEmpty)
          : stock.isNotEmpty;
      if (canAct) return;
      turn = (turn + 1) % names.length;
    }
  }

  @override
  List<int> get placements =>
      CardGame.rankByScore([for (final b in books) b.length]);

  @override
  TableView view(int seat) {
    String status;
    if (isOver) {
      final best = books.map((b) => b.length).reduce(max);
      final winners = [
        for (var i = 0; i < names.length; i++)
          if (books[i].length == best) i,
      ];
      status = winners.contains(seat)
          ? (winners.length == 1 ? 'You win!' : 'You tie for the win!')
          : '${winners.map((w) => names[w]).join(' and ')} win${winners.length == 1 ? 's' : ''}.';
    } else if (seat == turn) {
      status = hands[seat].isEmpty
          ? 'You are out of cards. Draw one.'
          : 'Tap a card to ask someone for that rank.';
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
            detail: '${books[i].length} book${books[i].length == 1 ? '' : 's'}',
            toAct: !isOver && i == turn,
            lastAction: lastAction[i],
          ),
      ],
      hand: seat >= 0 ? sortByRank(hands[seat]) : const [],
      piles: [
        PileView(
          id: 'stock',
          label: 'Pond',
          cards: [if (stock.isNotEmpty) const CardSlot.hidden()],
          count: stock.length,
        ),
        for (var i = 0; i < names.length; i++)
          if (books[i].isNotEmpty)
            PileView(
              id: 'books$i',
              label: '${names[i]}\'s books',
              owner: i,
              layout: PileLayout.fan,
              capacity: 7,
              cards: [for (final r in books[i]) CardSlot(Card(r, Suit.spades))],
            ),
      ],
      moves: moves(seat),
      status: status,
      log: events,
      scores: [
        ['Player', 'Books'],
        for (var i = 0; i < names.length; i++) [names[i], '${books[i].length}'],
      ],
      over: isOver,
      seatPileCards: 7,
      extra: {
        // Public knowledge: what each player has asked for recently, which
        // tells everyone a rank they hold.
        'asked': lastAction,
      },
    );
  }
}

/// Remembers what opponents asked for (they must hold that rank) and asks
/// them for it; otherwise asks for the rank it holds most of.
class GoFishBot extends Bot {
  final BotLevel level;
  const GoFishBot([this.level = BotLevel.normal]);

  @override
  String choose(TableView view, Random rng) {
    final moves = view.moves;
    if (moves.length == 1) return moves.first.id;
    if (level == BotLevel.easy) return moves[rng.nextInt(moves.length)].id;
    final counts = <int, int>{};
    for (final c in view.hand) {
      counts[c.rank] = (counts[c.rank] ?? 0) + 1;
    }
    // "Asked Bob for sevens" means the asker holds a seven.
    final asked = (view.extra['asked'] as List?) ?? const [];
    final known = <(int, int)>{};
    for (var s = 0; s < asked.length; s++) {
      final a = asked[s] as String?;
      if (a == null || s == view.you) continue;
      final m = RegExp(r'for (\w+)$').firstMatch(a);
      if (m == null) continue;
      for (var r = 1; r <= 13; r++) {
        if (Card.rankWord(r, plural: true).toLowerCase() == m.group(1)) {
          known.add((s, r));
        }
      }
    }
    MoveOption? best;
    var bestScore = -1.0;
    for (final m in moves) {
      final p = m.id.split(':');
      final target = int.parse(p[1]), rank = int.parse(p[2]);
      var score = (counts[rank] ?? 0) + rng.nextDouble();
      if (known.contains((target, rank))) score += 10;
      final hc = view.seats[target].handCount;
      score += hc / 20;
      if (score > bestScore) {
        bestScore = score;
        best = m;
      }
    }
    return best!.id;
  }
}
