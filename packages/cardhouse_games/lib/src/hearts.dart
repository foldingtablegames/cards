import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

enum PassDirection { left, right, across, hold }

/// Hearts for four players.
///
/// Each hand everyone passes three cards (left, right, across, then no
/// pass). The 2♣ leads the first trick. Follow suit if you can. Hearts
/// can't be led until one has been thrown, and no points may be thrown on
/// the first trick unless you have nothing else. Each heart is 1 point and
/// the Q♠ is 13. Take all 26 and you shoot the moon: everyone else gets 26.
/// The game ends when someone reaches [target]; lowest score wins.
class Hearts extends CardGame {
  static const queen = Card(12, Suit.spades);
  static const twoClubs = Card(2, Suit.clubs);

  final int target;
  final List<int> scores;
  final List<List<Card>> hands = List.generate(4, (_) => <Card>[]);
  final List<List<Card>> taken = List.generate(4, (_) => <Card>[]);
  final List<Set<Card>> passing = List.generate(4, (_) => <Card>{});
  final List<bool> passConfirmed = List.filled(4, false);

  int handNumber = 0;
  bool passingPhase = false;
  bool heartsBroken = false;
  int tricksPlayed = 0;
  int leader = 0;
  int turn = 0;

  /// Cards in the current trick, by seat.
  final List<Card?> trick = List.filled(4, null);
  List<Card?> lastTrick = List.filled(4, null);
  int? lastTrickWinner;
  final List<List<int>> history = [];

  Hearts(super.names, {super.random, this.target = 100})
    : scores = List.filled(4, 0) {
    if (names.length != 4) throw ArgumentError('Hearts needs 4 players');
    _deal();
  }

  @override
  String get gameId => 'hearts';

  PassDirection get passDirection => PassDirection.values[handNumber % 4];

  int passTarget(int seat) => switch (passDirection) {
    PassDirection.left => (seat + 1) % 4,
    PassDirection.right => (seat + 3) % 4,
    PassDirection.across => (seat + 2) % 4,
    PassDirection.hold => seat,
  };

  void _deal() {
    final deck = shuffledDeck(random);
    for (var i = 0; i < 4; i++) {
      hands[i]
        ..clear()
        ..addAll(deck.sublist(i * 13, i * 13 + 13));
      taken[i].clear();
      passing[i].clear();
      passConfirmed[i] = false;
    }
    heartsBroken = false;
    tricksPlayed = 0;
    trick.fillRange(0, 4, null);
    passingPhase = passDirection != PassDirection.hold;
    if (passingPhase) {
      addLog('Hand ${handNumber + 1}: pass three cards ${passDirection.name}.');
    } else {
      addLog('Hand ${handNumber + 1}: no passing.');
      _startPlay();
    }
  }

  void _startPlay() {
    passingPhase = false;
    leader = turn = [
      for (var i = 0; i < 4; i++)
        if (hands[i].contains(twoClubs)) i,
    ].single;
  }

  @override
  bool get isOver => scores.any((s) => s >= target) && !_handInProgress;

  bool get _handInProgress => tricksPlayed > 0 && tricksPlayed < 13;

  @override
  List<int> get awaiting {
    if (isOver) return const [];
    if (passingPhase) {
      return [
        for (var i = 0; i < 4; i++)
          if (!passConfirmed[i]) i,
      ];
    }
    return [turn];
  }

  static int points(Card c) =>
      c.suit == Suit.hearts ? 1 : (c == queen ? 13 : 0);

  bool get _firstTrick => tricksPlayed == 0;

  /// Cards [seat] may legally play to the current trick.
  List<Card> legalCards(int seat) {
    final hand = hands[seat];
    final led = trick[leader];
    if (led == null) {
      if (_firstTrick) return [twoClubs];
      final nonHearts = hand.where((c) => c.suit != Suit.hearts).toList();
      return heartsBroken || nonHearts.isEmpty ? hand.toList() : nonHearts;
    }
    final follow = hand.where((c) => c.suit == led.suit).toList();
    if (follow.isNotEmpty) return follow;
    if (_firstTrick) {
      final clean = hand.where((c) => points(c) == 0).toList();
      if (clean.isNotEmpty) return clean;
    }
    return hand.toList();
  }

  @override
  List<MoveOption> moves(int seat) {
    if (isOver || seat < 0) return const [];
    if (passingPhase) {
      if (passConfirmed[seat]) return const [];
      final chosen = passing[seat];
      return [
        if (chosen.length < 3)
          for (final c in hands[seat])
            if (!chosen.contains(c))
              MoveOption('pass:${c.code}', 'Pass ${c.label}', card: c.code),
        for (final c in chosen)
          MoveOption(
            'unpass:${c.code}',
            'Keep ${c.label}',
            pile: 'passing',
            index: chosen.toList().indexOf(c),
          ),
        if (chosen.length == 3)
          MoveOption(
            'confirm',
            'Pass ${passDirection.name == 'across' ? 'across' : 'to the ${passDirection.name}'}',
          ),
      ];
    }
    if (seat != turn) return const [];
    return [
      for (final c in legalCards(seat))
        MoveOption('play:${c.code}', 'Play ${c.label}', card: c.code),
    ];
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final parts = moveId.split(':');
    switch (parts[0]) {
      case 'pass':
        passing[seat].add(Card.parse(parts[1]));
      case 'unpass':
        passing[seat].remove(Card.parse(parts[1]));
      case 'confirm':
        passConfirmed[seat] = true;
        if (passConfirmed.every((x) => x)) _exchange();
      case 'play':
        _playCard(seat, Card.parse(parts[1]));
    }
  }

  void _exchange() {
    final outgoing = [for (final p in passing) p.toList()];
    for (var i = 0; i < 4; i++) {
      hands[i].removeWhere(passing[i].contains);
    }
    for (var i = 0; i < 4; i++) {
      hands[passTarget(i)].addAll(outgoing[i]);
    }
    addLog('Cards passed ${passDirection.name}.');
    _startPlay();
  }

  void _playCard(int seat, Card c) {
    hands[seat].remove(c);
    trick[seat] = c;
    if (c.suit == Suit.hearts && !heartsBroken) {
      heartsBroken = true;
      addLog('Hearts are broken.');
    }
    turn = (turn + 1) % 4;
    if (trick.every((t) => t != null)) _finishTrick();
  }

  void _finishTrick() {
    final led = trick[leader]!.suit;
    var winner = leader;
    for (var i = 0; i < 4; i++) {
      final c = trick[i]!;
      if (c.suit == led && c.aceHigh > trick[winner]!.aceHigh) winner = i;
    }
    final pts = trick.fold(0, (n, c) => n + points(c!));
    taken[winner].addAll(trick.cast<Card>());
    addLog('${names[winner]} took the trick${pts > 0 ? ' (+$pts)' : ''}.');
    lastTrick = List.of(trick);
    lastTrickWinner = winner;
    trick.fillRange(0, 4, null);
    tricksPlayed++;
    leader = turn = winner;
    if (tricksPlayed == 13) _scoreHand();
  }

  /// Scores the hand as it stands. For tests.
  void debugScoreHand() => _scoreHand();

  void _scoreHand() {
    final pts = [for (final t in taken) t.fold(0, (n, c) => n + points(c))];
    final moon = pts.indexWhere((p) => p == 26);
    if (moon >= 0) {
      addLog('${names[moon]} shot the moon!');
      for (var i = 0; i < 4; i++) {
        pts[i] = i == moon ? 0 : 26;
      }
    }
    for (var i = 0; i < 4; i++) {
      scores[i] += pts[i];
    }
    history.add(pts);
    addLog(
      'Hand ${handNumber + 1} scores: ${[for (var i = 0; i < 4; i++) '${names[i]} ${pts[i]}'].join(', ')}.',
    );
    handNumber++;
    tricksPlayed = 0;
    if (!scores.any((s) => s >= target)) _deal();
  }

  @override
  List<int> get placements => CardGame.rankByScore(scores, lowWins: true);

  @override
  TableView view(int seat) {
    final handPts = [
      for (final t in taken) t.fold(0, (n, c) => n + Hearts.points(c)),
    ];
    String status;
    if (isOver) {
      final best = scores.reduce(min);
      status = seat >= 0 && scores[seat] == best
          ? 'You win with ${scores[seat]}!'
          : '${names[scores.indexOf(best)]} wins with $best.';
    } else if (passingPhase) {
      status = seat >= 0 && !passConfirmed[seat]
          ? 'Choose three cards to pass ${passDirection == PassDirection.across ? 'across' : 'to the ${passDirection.name}'} (${passing[seat].length}/3).'
          : 'Waiting for the others to pass.';
    } else if (seat == turn) {
      status = trick[leader] == null
          ? (_firstTrick ? 'Lead the 2♣.' : 'Your lead.')
          : 'Follow ${trick[leader]!.suit.plural} if you can.';
    } else {
      status = 'Waiting for ${names[turn]}.';
    }
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var i = 0; i < 4; i++)
          SeatView(
            seat: i,
            name: names[i],
            handCount: hands[i].length,
            detail:
                '${scores[i]} pts${handPts[i] > 0 ? ' (+${handPts[i]})' : ''}',
            toAct: awaiting.contains(i),
          ),
      ],
      hand: seat >= 0
          ? sortBySuit(
              hands[seat].where(
                (c) => !passingPhase || !passing[seat].contains(c),
              ),
            )
          : const [],
      piles: [
        for (var i = 0; i < 4; i++)
          PileView(
            id: 'played$i',
            label: names[i],
            owner: i,
            cards: [if (trick[i] != null) CardSlot(trick[i])],
          ),
        // One spot in the middle that is always there: the cards you are
        // passing during the pass, the last trick during play.
        if (passingPhase)
          PileView(
            id: 'passing',
            label: 'Passing',
            layout: PileLayout.fan,
            capacity: 4,
            cards: [
              if (seat >= 0)
                for (final c in passing[seat]) CardSlot(c),
            ],
          )
        else
          PileView(
            id: 'lastTrick',
            label: lastTrickWinner == null
                ? 'Last trick'
                : 'Last trick (${names[lastTrickWinner!]})',
            layout: PileLayout.fan,
            capacity: 4,
            cards: [
              if (lastTrickWinner != null)
                for (final c in lastTrick) CardSlot(c),
            ],
          ),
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
        for (var i = 0; i < 4; i++)
          [names[i], for (final h in history) '${h[i]}', '${scores[i]}'],
      ],
      over: isOver,
      seatPileCards: 1,
      extra: {
        'leader': leader,
        'trick': [for (final c in trick) c?.code],
        'heartsBroken': heartsBroken,
        'passing': passingPhase,
        'taken': [
          for (final t in taken)
            [
              for (final c in t)
                if (points(c) > 0) c.code,
            ],
        ],
      },
    );
  }
}

/// A sensible Hearts player: passes its most dangerous cards, ducks under
/// the winning card when it can, dumps the Q♠ and high hearts when void.
class HeartsBot extends Bot {
  final BotLevel level;
  const HeartsBot([this.level = BotLevel.normal]);

  @override
  String choose(TableView view, Random rng) {
    final moves = view.moves;
    if (level == BotLevel.easy && rng.nextDouble() < 0.35) {
      final plays = moves.where((m) => !m.id.startsWith('unpass')).toList();
      return plays[rng.nextInt(plays.length)].id;
    }
    if (view.extra['passing'] == true) return _pass(view);
    final cards = [for (final m in moves) Card.parse(m.card!)];
    return 'play:${_play(view, cards).code}';
  }

  String _pass(TableView view) {
    if (view.moves.any((m) => m.id == 'confirm')) return 'confirm';
    final options = [
      for (final m in view.moves)
        if (m.id.startsWith('pass:')) Card.parse(m.card!),
    ];
    final hand = view.hand;
    final spades = hand.where((c) => c.suit == Suit.spades).length;
    double danger(Card c) {
      if (c == Hearts.queen) return spades >= 5 ? 0 : 100;
      if (c.suit == Suit.spades && c.aceHigh > 12) return spades >= 5 ? 2 : 60;
      final suitLen = hand.where((x) => x.suit == c.suit).length;
      return c.aceHigh + (c.suit == Suit.hearts ? 4 : 0) + (13 - suitLen) / 2;
    }

    options.sort((a, b) => danger(b).compareTo(danger(a)));
    return 'pass:${options.first.code}';
  }

  Card _play(TableView view, List<Card> legal) {
    final trick = [
      for (final c in view.extra['trick'] as List)
        c == null ? null : Card.parse(c as String),
    ];
    final leader = view.extra['leader'] as int;
    final led = trick[leader];
    final played = trick.whereType<Card>().toList();
    int high(List<Card> l) => l.fold(0, (m, c) => max(m, c.aceHigh));
    legal.sort((a, b) => a.aceHigh - b.aceHigh);

    if (led == null) {
      // Lead low from a suit that's safe; avoid leading spades when holding the queen.
      final hasQueen = view.hand.contains(Hearts.queen);
      final safe = legal
          .where(
            (c) => !(c.suit == Suit.spades && (hasQueen || c.aceHigh > 12)),
          )
          .toList();
      return (safe.isNotEmpty ? safe : legal).first;
    }
    final following = legal.first.suit == led.suit;
    if (following) {
      final winning = high(played.where((c) => c.suit == led.suit).toList());
      final under = legal.where((c) => c.aceHigh < winning).toList();
      final pts = played.fold(0, (n, c) => n + Hearts.points(c));
      final last = played.length == 3;
      if (under.isNotEmpty) {
        // Never give yourself the queen on a spade trick if avoidable.
        return under.last;
      }
      if (last && pts == 0) {
        final noQueen = legal.where((c) => c != Hearts.queen).toList();
        return (noQueen.isNotEmpty ? noQueen : legal).last;
      }
      final noQueen = legal.where((c) => c != Hearts.queen).toList();
      return (noQueen.isNotEmpty ? noQueen : legal).first;
    }
    // Void in the led suit: dump the worst card.
    if (legal.contains(Hearts.queen)) return Hearts.queen;
    final highSpades = legal.where(
      (c) => c.suit == Suit.spades && c.aceHigh > 12,
    );
    if (highSpades.isNotEmpty && !view.hand.contains(Hearts.queen)) {
      return highSpades.last;
    }
    final hearts = legal.where((c) => c.suit == Suit.hearts).toList();
    if (hearts.isNotEmpty) return hearts.last;
    return legal.last;
  }
}
