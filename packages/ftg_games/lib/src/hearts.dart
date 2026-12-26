import 'dart:math';

import 'package:ftg_core/ftg_core.dart';

import 'trick.dart';

enum PassDirection { left, right, across, hold }

/// Hearts for four players, on the shared [TrickGame] machinery.
///
/// Each hand everyone passes three cards (left, right, across, then no
/// pass). The 2♣ leads the first trick. Follow suit if you can. Hearts
/// can't be led until one has been thrown, and no points may be thrown on
/// the first trick unless you have nothing else. Each heart is 1 point and
/// the Q♠ is 13. Take all 26 and you shoot the moon: everyone else gets 26.
/// The game ends when someone reaches [target]; lowest score wins.
class Hearts extends TrickGame {
  static const queen = Card(12, Suit.spades);
  static const twoClubs = Card(2, Suit.clubs);

  final int target;
  final List<int> scores;
  final List<List<Card>> taken = List.generate(4, (_) => <Card>[]);
  final List<Set<Card>> passing = List.generate(4, (_) => <Card>{});
  final List<bool> passConfirmed = List.filled(4, false);

  bool passingPhase = false;
  bool heartsBroken = false;
  final List<List<int>> history = [];

  Hearts(super.names, {super.random, this.target = 100})
    : scores = List.filled(4, 0) {
    if (names.length != 4) throw ArgumentError('Hearts needs 4 players');
    deal();
  }

  @override
  String get gameId => 'hearts';

  @override
  int get handSize => 13;

  PassDirection get passDirection => PassDirection.values[handNumber % 4];

  int passTarget(int seat) => switch (passDirection) {
    PassDirection.left => (seat + 1) % 4,
    PassDirection.right => (seat + 3) % 4,
    PassDirection.across => (seat + 2) % 4,
    PassDirection.hold => seat,
  };

  @override
  void dealt(List<Card> rest) {
    for (var i = 0; i < 4; i++) {
      taken[i].clear();
      passing[i].clear();
      passConfirmed[i] = false;
    }
    heartsBroken = false;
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
    startPlay(
      [
        for (var i = 0; i < 4; i++)
          if (hands[i].contains(twoClubs)) i,
      ].single,
    );
  }

  static int points(Card c) =>
      c.suit == Suit.hearts ? 1 : (c == queen ? 13 : 0);

  bool get _firstTrick => tricksPlayed == 0;

  @override
  bool canLead(int seat, Card c) => heartsBroken || c.suit != Suit.hearts;

  @override
  bool wantsTricks(int seat) => false;

  /// Cards [seat] may legally play to the current trick: the shared rules,
  /// plus the 2♣ lead and no points on the first trick.
  @override
  List<Card> legalCards(int seat) {
    if (_firstTrick) {
      final l = led;
      if (l == null) return [twoClubs];
      final hand = hands[seat];
      final follow = hand.where((c) => c.suit == l.suit).toList();
      if (follow.isNotEmpty) return follow;
      final clean = hand.where((c) => points(c) == 0).toList();
      return clean.isNotEmpty ? clean : hand.toList();
    }
    return super.legalCards(seat);
  }

  // ---- The pass ----------------------------------------------------------

  @override
  List<int> get awaiting {
    if (finished) return const [];
    if (passingPhase) {
      return [
        for (var i = 0; i < 4; i++)
          if (!passConfirmed[i]) i,
      ];
    }
    return super.awaiting;
  }

  @override
  List<MoveOption> moves(int seat) {
    if (passingPhase && !finished && seat >= 0) return auctionMoves(seat);
    return super.moves(seat);
  }

  /// Hearts has no auction; its moves before play are the pass.
  @override
  List<MoveOption> auctionMoves(int seat) {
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

  @override
  void playAuction(int seat, String id) {
    final parts = id.split(':');
    switch (parts[0]) {
      case 'pass':
        passing[seat].add(Card.parse(parts[1]));
      case 'unpass':
        passing[seat].remove(Card.parse(parts[1]));
      case 'confirm':
        passConfirmed[seat] = true;
        if (passConfirmed.every((x) => x)) _exchange();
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

  // ---- Play and scoring --------------------------------------------------

  @override
  void playCard(int seat, Card c) {
    if (c.suit == Suit.hearts && !heartsBroken) {
      heartsBroken = true;
      addLog('Hearts are broken.');
    }
    super.playCard(seat, c);
  }

  @override
  void trickTaken(int winner, List<Card?> cards) {
    final won = cards.whereType<Card>().toList();
    final pts = won.fold(0, (n, c) => n + points(c));
    taken[winner].addAll(won);
    addLog('${names[winner]} took the trick${pts > 0 ? ' (+$pts)' : ''}.');
  }

  /// Scores the hand as it stands. For tests.
  void debugScoreHand() => handFinished();

  @override
  void handFinished() {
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
    if (scores.any((s) => s >= target)) {
      finished = true;
    } else {
      dealer = (dealer + 1) % 4;
      deal();
    }
  }

  @override
  List<num> get standings => [for (final s in scores) -s];

  // ---- View --------------------------------------------------------------

  int _handPoints(int seat) => taken[seat].fold(0, (n, c) => n + points(c));

  /// During the pass, the cards being passed leave the hand for the
  /// passing spot.
  @override
  List<Card> displayOrder(int seat) => sortBySuit(
    hands[seat].where((c) => !passingPhase || !passing[seat].contains(c)),
  );

  @override
  String seatDetail(int seat) {
    final h = _handPoints(seat);
    return '${scores[seat]} pts${h > 0 ? ' (+$h)' : ''}';
  }

  @override
  String statusFor(int seat) {
    if (finished) {
      final best = scores.reduce(min);
      return seat >= 0 && scores[seat] == best
          ? 'You win with ${scores[seat]}!'
          : '${names[scores.indexOf(best)]} wins with $best.';
    }
    if (passingPhase) {
      return seat >= 0 && !passConfirmed[seat]
          ? 'Choose three cards to pass ${passDirection == PassDirection.across ? 'across' : 'to the ${passDirection.name}'} (${passing[seat].length}/3).'
          : 'Waiting for the others to pass.';
    }
    if (seat == turn) {
      final l = led;
      return l == null
          ? (_firstTrick ? 'Lead the 2♣.' : 'Your lead.')
          : 'Follow ${l.suit.plural} if you can.';
    }
    return 'Waiting for ${names[turn]}.';
  }

  /// One spot in the middle that is always there: the cards you are
  /// passing during the pass, the last trick during play.
  @override
  PileView lastTrickPile(int seat) => passingPhase
      ? PileView(
          id: 'passing',
          label: 'Passing',
          layout: PileLayout.fan,
          capacity: 4,
          cards: [
            if (seat >= 0)
              for (final c in passing[seat]) CardSlot(c),
          ],
        )
      : super.lastTrickPile(seat);

  @override
  List<List<String>> get scoreSheet => [
    ['Player', for (var h = 0; h < history.length; h++) 'H${h + 1}', 'Total'],
    for (var i = 0; i < 4; i++)
      [names[i], for (final h in history) '${h[i]}', '${scores[i]}'],
  ];

  @override
  Map<String, Object?> extraFor(int seat) => {
    'heartsBroken': heartsBroken,
    'passing': passingPhase,
    'taken': [
      for (final t in taken)
        [
          for (final c in t)
            if (points(c) > 0) c.code,
        ],
    ],
  };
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
