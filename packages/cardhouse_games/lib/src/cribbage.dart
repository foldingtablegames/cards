import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';

/// Cribbage for 2, 3 or 4 players (partners with four), pegged to [target].
///
/// Two players get six cards and throw two to the dealer's crib; three or
/// four get five and throw one (with three, one card from the deck goes in
/// too). A starter card is cut; a Jack gives the dealer 2 ("his heels").
///
/// In the play, players lay cards in turn keeping a running count up to 31:
/// 15 and 31 score 2, pairs 2 (three of a kind 6, four 12), runs score their
/// length. A player who can't play passes ("go"); the last to play scores 1
/// (or 2 at 31) and the count starts again.
///
/// Then each hand is shown with the starter, dealer last, then the crib:
/// 2 for each fifteen, 2 per pair, run length, 4 for a flush in hand (5
/// with the starter; the crib needs all five), and 1 for the Jack of the
/// starter's suit ("nobs"). First to reach [target] wins, at once.
class Cribbage extends CardGame {
  final int target;
  final List<List<Card>> hands;
  final List<List<Card>> kept;
  final List<List<Card>> played;
  final List<List<Card>> throwing;
  final List<bool> thrown;
  final List<bool> ready;
  final List<String?> lastAction;
  late final List<int> score;
  late final List<int> back;
  final List<Card> crib = [];
  final List<Card> sequence = [];
  Card? starter;
  int count = 0;
  int dealer = 0;
  int turn = 0;
  int? lastPlayer;
  int handNumber = 0;

  /// discard, play, show
  String phase = 'discard';
  bool finished = false;
  final List<String> showLines = [];

  Cribbage(super.names, {super.random, this.target = 121})
    : hands = List.generate(names.length, (_) => <Card>[]),
      kept = List.generate(names.length, (_) => <Card>[]),
      played = List.generate(names.length, (_) => <Card>[]),
      throwing = List.generate(names.length, (_) => <Card>[]),
      thrown = List.filled(names.length, false),
      ready = List.filled(names.length, false),
      lastAction = List.filled(names.length, null) {
    if (names.length < 2 || names.length > 4) {
      throw ArgumentError('Cribbage needs 2 to 4 players');
    }
    score = List.filled(sideCount, 0);
    back = List.filled(sideCount, 0);
    dealer = random.nextInt(names.length);
    _deal();
  }

  @override
  String get gameId => 'cribbage';

  bool get partnerships => names.length == 4;
  int get sideCount => partnerships ? 2 : names.length;
  int sideOf(int seat) => partnerships ? seat % 2 : seat;
  String sideName(int side) =>
      partnerships ? '${names[side]} & ${names[side + 2]}' : names[side];

  @override
  List<int>? get teams => partnerships ? const [0, 1, 0, 1] : null;

  int get dealCount => names.length == 2 ? 6 : 5;
  int get throwCount => names.length == 2 ? 2 : 1;

  static int value(Card c) => min(c.rank, 10);

  void _deal() {
    final deck = shuffledDeck(random);
    for (var s = 0; s < names.length; s++) {
      hands[s]
        ..clear()
        ..addAll(deck.take(dealCount));
      deck.removeRange(0, dealCount);
      kept[s].clear();
      played[s].clear();
      throwing[s].clear();
      thrown[s] = false;
      ready[s] = false;
      lastAction[s] = null;
    }
    crib.clear();
    if (names.length == 3) crib.add(deck.removeLast());
    starter = deck.removeLast();
    _starterShown = false;
    sequence.clear();
    count = 0;
    lastPlayer = null;
    showLines.clear();
    phase = 'discard';
    addLog(
      'Hand ${handNumber + 1}: ${names[dealer]} deals. Throw ${throwCount == 1 ? 'one card' : 'two cards'} to the crib.',
    );
  }

  bool _starterShown = false;

  // ---- Scoring -----------------------------------------------------------

  /// Points for [hand] with [starter], and why.
  static (int, List<String>) scoreHand(
    List<Card> hand,
    Card starter, {
    bool isCrib = false,
  }) {
    final all = [...hand, starter];
    final why = <String>[];
    var pts = 0;
    // Fifteens.
    var fifteens = 0;
    for (var mask = 1; mask < 1 << all.length; mask++) {
      var sum = 0;
      for (var i = 0; i < all.length; i++) {
        if (mask & (1 << i) != 0) sum += value(all[i]);
      }
      if (sum == 15) fifteens++;
    }
    if (fifteens > 0) {
      pts += fifteens * 2;
      why.add('fifteen ${fifteens * 2}');
    }
    // Pairs.
    var pairs = 0;
    for (var i = 0; i < all.length; i++) {
      for (var j = i + 1; j < all.length; j++) {
        if (all[i].rank == all[j].rank) pairs++;
      }
    }
    if (pairs > 0) {
      pts += pairs * 2;
      why.add('pairs ${pairs * 2}');
    }
    // Runs: the longest length, counted as often as it occurs.
    for (var len = all.length; len >= 3; len--) {
      var runs = 0;
      for (var mask = 1; mask < 1 << all.length; mask++) {
        final pick = [
          for (var i = 0; i < all.length; i++)
            if (mask & (1 << i) != 0) all[i].rank,
        ];
        if (pick.length != len) continue;
        pick.sort();
        var ok = true;
        for (var i = 1; i < pick.length; i++) {
          if (pick[i] != pick[i - 1] + 1) ok = false;
        }
        if (ok) runs++;
      }
      if (runs > 0) {
        pts += runs * len;
        why.add('run${runs > 1 ? 's' : ''} ${runs * len}');
        break;
      }
    }
    // Flush.
    if (hand.every((c) => c.suit == hand.first.suit)) {
      if (starter.suit == hand.first.suit) {
        pts += 5;
        why.add('flush 5');
      } else if (!isCrib) {
        pts += 4;
        why.add('flush 4');
      }
    }
    // Nobs.
    if (hand.any((c) => c.rank == 11 && c.suit == starter.suit)) {
      pts += 1;
      why.add('nobs 1');
    }
    return (pts, why);
  }

  /// Points for laying the last card of [seq], whose total is [count].
  static int pegPoints(List<Card> seq, int count) {
    var pts = 0;
    if (count == 15 || count == 31) pts += 2;
    // Pairs.
    var same = 1;
    for (var i = seq.length - 2; i >= 0; i--) {
      if (seq[i].rank != seq.last.rank) break;
      same++;
    }
    pts += const [0, 0, 2, 6, 12][same];
    // Runs among the last cards.
    for (var len = seq.length; len >= 3; len--) {
      final tail = [for (final c in seq.sublist(seq.length - len)) c.rank]
        ..sort();
      var ok = true;
      for (var i = 1; i < tail.length; i++) {
        if (tail[i] != tail[i - 1] + 1) ok = false;
      }
      if (ok) {
        pts += len;
        break;
      }
    }
    return pts;
  }

  void _peg(int seat, int pts, String why) {
    if (pts <= 0 || finished) return;
    final side = sideOf(seat);
    back[side] = score[side];
    score[side] = min(target, score[side] + pts);
    addLog('${names[seat]} pegs $pts for $why.');
    if (score[side] >= target) {
      finished = true;
      addLog('${sideName(side)} reach $target and win!');
    }
  }

  // ---- Moves -------------------------------------------------------------

  @override
  bool get isOver => finished;

  @override
  List<int> get awaiting {
    if (finished) return const [];
    switch (phase) {
      case 'discard':
        return [
          for (var s = 0; s < names.length; s++)
            if (!thrown[s]) s,
        ];
      case 'play':
        return [turn];
      default:
        return [
          for (var s = 0; s < names.length; s++)
            if (!ready[s]) s,
        ];
    }
  }

  bool canPlay(int seat, Card c) => count + value(c) <= 31;

  @override
  List<MoveOption> moves(int seat) {
    if (finished || seat < 0) return const [];
    switch (phase) {
      case 'discard':
        if (thrown[seat]) return const [];
        final t = throwing[seat];
        return [
          if (t.length < throwCount)
            for (final c in hands[seat])
              MoveOption('throw:${c.code}', 'Throw ${c.label}', card: c.code),
          for (var i = 0; i < t.length; i++)
            MoveOption(
              'keep:${t[i].code}',
              'Keep ${t[i].label}',
              pile: 'crib',
              index: crib.length + i,
            ),
          if (t.length == throwCount)
            MoveOption(
              'confirm',
              seat == dealer ? 'To my crib' : 'To ${names[dealer]}\'s crib',
            ),
        ];
      case 'play':
        if (seat != turn) return const [];
        return [
          for (final c in hands[seat])
            if (canPlay(seat, c))
              MoveOption('play:${c.code}', 'Play ${c.label}', card: c.code),
        ];
      default:
        if (ready[seat]) return const [];
        return [const MoveOption('next', 'Next hand')];
    }
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final parts = moveId.split(':');
    switch (parts[0]) {
      case 'throw':
        final c = Card.parse(parts[1]);
        hands[seat].remove(c);
        throwing[seat].add(c);
      case 'keep':
        final c = Card.parse(parts[1]);
        throwing[seat].remove(c);
        hands[seat].add(c);
      case 'confirm':
        crib.addAll(throwing[seat]);
        throwing[seat].clear();
        thrown[seat] = true;
        lastAction[seat] = 'Threw to the crib';
        if (thrown.every((x) => x)) _startPlay();
      case 'play':
        _playCard(seat, Card.parse(parts[1]));
      case 'next':
        ready[seat] = true;
        if (ready.every((x) => x)) {
          handNumber++;
          dealer = (dealer + 1) % names.length;
          _deal();
        }
    }
  }

  void _startPlay() {
    for (var s = 0; s < names.length; s++) {
      kept[s]
        ..clear()
        ..addAll(hands[s]);
      lastAction[s] = null;
    }
    _starterShown = true;
    addLog('The starter is ${starter!.label}.');
    if (starter!.rank == 11) _peg(dealer, 2, 'his heels');
    phase = 'play';
    turn = (dealer + 1) % names.length;
    _skipStuck();
  }

  void _playCard(int seat, Card c) {
    hands[seat].remove(c);
    played[seat].add(c);
    sequence.add(c);
    count += value(c);
    lastPlayer = seat;
    lastAction[seat] = '${c.label} · $count';
    final pts = pegPoints(sequence, count);
    _peg(
      seat,
      pts,
      count == 31 ? '31' : (count == 15 ? 'fifteen' : 'pairs and runs'),
    );
    if (finished) return;
    if (count == 31) {
      _resetCount();
      turn = _next(seat);
    } else {
      turn = _next(seat);
    }
    _skipStuck();
  }

  int _next(int s) => (s + 1) % names.length;

  /// Passes players who can't play ("go"), scores the go, and resets the
  /// count when nobody can play; moves on to the show when cards run out.
  void _skipStuck() {
    while (!finished) {
      if (hands.every((h) => h.isEmpty)) {
        if (count != 0 && lastPlayer != null) _peg(lastPlayer!, 1, 'last card');
        _show();
        return;
      }
      final anyone = [
        for (var s = 0; s < names.length; s++)
          if (hands[s].any((c) => canPlay(s, c))) s,
      ];
      if (anyone.isEmpty) {
        if (lastPlayer != null) _peg(lastPlayer!, 1, 'go');
        _resetCount();
        turn = lastPlayer == null ? turn : _next(lastPlayer!);
        continue;
      }
      if (hands[turn].any((c) => canPlay(turn, c))) return;
      if (hands[turn].isNotEmpty) lastAction[turn] = 'Go';
      turn = _next(turn);
    }
  }

  void _resetCount() {
    count = 0;
    sequence.clear();
  }

  void _show() {
    phase = 'show';
    showLines.clear();
    final order = [
      for (var i = 1; i <= names.length; i++) (dealer + i) % names.length,
    ];
    for (final s in order) {
      final (pts, why) = scoreHand(kept[s], starter!);
      showLines.add(
        '${names[s]}: $pts${why.isEmpty ? '' : ' (${why.join(', ')})'}',
      );
      lastAction[s] = 'Hand $pts';
      _peg(s, pts, 'their hand');
      if (finished) return;
    }
    final (pts, why) = scoreHand(crib, starter!, isCrib: true);
    showLines.add('Crib: $pts${why.isEmpty ? '' : ' (${why.join(', ')})'}');
    lastAction[dealer] =
        'Hand ${scoreHand(kept[dealer], starter!).$1} · crib $pts';
    _peg(dealer, pts, 'the crib');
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
          ? 'You win!'
          : '${sideName(w)} win.';
    }
    switch (phase) {
      case 'discard':
        if (seat < 0 || thrown[seat]) {
          return 'Waiting for the others to throw to the crib.';
        }
        final whose = seat == dealer ? 'your' : '${names[dealer]}\'s';
        return 'Throw ${throwCount == 1 ? 'a card' : 'two cards'} to $whose crib (${throwing[seat].length}/$throwCount).';
      case 'play':
        if (seat == turn) return 'Count is $count. Play a card.';
        return 'Count is $count. Waiting for ${names[turn]}.';
      default:
        return showLines.join(' · ');
    }
  }

  @override
  TableView view(int seat) {
    final showing = phase == 'show' || finished;
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var i = 0; i < names.length; i++)
          SeatView(
            seat: i,
            name: names[i],
            handCount: hands[i].length + throwing[i].length,
            detail:
                '${score[sideOf(i)]} pts${partnerships ? ' (team)' : ''}\n${i == dealer ? 'Dealer · crib' : ''}',
            toAct: awaiting.contains(i),
            team: teams?[i],
            lastAction: lastAction[i],
          ),
      ],
      hand: seat >= 0 ? sortByRank(hands[seat]) : const [],
      piles: [
        for (var i = 0; i < names.length; i++)
          PileView(
            id: 'played$i',
            label: phase == 'show' ? '${names[i]}\'s hand' : names[i],
            owner: i,
            layout: PileLayout.fan,
            capacity: 4,
            cards: [
              for (final c in phase == 'show' ? kept[i] : played[i])
                CardSlot(c),
            ],
          ),
        PileView(
          id: 'starter',
          label: 'Starter',
          capacity: 1,
          cards: [CardSlot(_starterShown ? starter : null)],
        ),
        PileView(
          id: 'pegging',
          label: phase == 'play' ? 'Count $count' : 'Count',
          layout: PileLayout.fan,
          capacity: 8,
          cards: [for (final c in sequence) CardSlot(c)],
        ),
        PileView(
          id: 'crib',
          label: seat == dealer ? 'Your crib' : "${names[dealer]}'s crib",
          layout: PileLayout.fan,
          capacity: 4,
          cards: [
            for (final c in crib) CardSlot(showing ? c : null),
            if (seat >= 0)
              for (final c in throwing[seat]) CardSlot(c),
          ],
        ),
      ],
      moves: moves(seat),
      status: _status(seat),
      log: events,
      scores: [
        ['Side', 'Score'],
        for (var s = 0; s < sideCount; s++) [sideName(s), '${score[s]}'],
      ],
      over: finished,
      seatPileCards: 4,
      extra: {
        'phase': phase,
        'count': count,
        'sequence': [for (final c in sequence) c.code],
        'dealer': dealer,
        'crib': seat >= 0 && sideOf(dealer) == sideOf(seat),
        'throw': throwCount,
        'starter': _starterShown ? starter!.code : null,
        'pegBoard': {
          'target': target,
          'tracks': [
            for (var s = 0; s < sideCount; s++)
              {'name': sideName(s), 'front': score[s], 'back': back[s]},
          ],
        },
      },
    );
  }
}

/// Keeps the four cards worth most on average over every possible starter
/// (counting what it throws for or against its crib), and pegs for points
/// while avoiding counts of 5 and 21.
class CribbageBot extends Bot {
  final BotLevel level;
  const CribbageBot([this.level = BotLevel.normal]);

  @override
  String choose(TableView view, Random rng) {
    final x = view.extra;
    final ids = view.moves.map((m) => m.id).toList();
    if (level == BotLevel.easy && rng.nextDouble() < 0.3) {
      final real = ids.where((i) => !i.startsWith('keep:')).toList();
      if (real.isNotEmpty) return real[rng.nextInt(real.length)];
    }
    switch (x['phase']) {
      case 'discard':
        if (ids.contains('confirm')) return 'confirm';
        final hand = view.hand;
        final throwCount = x['throw'] as int;
        final myCrib = x['crib'] == true;
        final already = ids.where((i) => i.startsWith('keep:')).length;
        final toss = _bestThrow(hand, throwCount - already, myCrib);
        return 'throw:${toss.code}';
      case 'play':
        final seq = [
          for (final c in x['sequence'] as List) Card.parse(c as String),
        ];
        final count = x['count'] as int;
        Card? best;
        var bestV = -1000.0;
        for (final m in view.moves) {
          final c = Card.parse(m.card!);
          final n = count + Cribbage.value(c);
          var v = Cribbage.pegPoints([...seq, c], n) * 10.0;
          if (n == 5 || n == 21) v -= 6;
          if (n < 15 && n + 10 >= 15) v -= 2;
          v -= Cribbage.value(c) * 0.1;
          if (v > bestV) {
            bestV = v;
            best = c;
          }
        }
        return 'play:${best!.code}';
      default:
        return ids.first;
    }
  }

  static Card _bestThrow(List<Card> hand, int n, bool myCrib) {
    if (n <= 0) return hand.first;
    final deck = fullDeck().where((c) => !hand.contains(c)).toList();
    var bestScore = -1e9;
    List<Card> bestToss = [hand.first];
    final size = hand.length;
    for (var mask = 0; mask < 1 << size; mask++) {
      final toss = [
        for (var i = 0; i < size; i++)
          if (mask & (1 << i) != 0) hand[i],
      ];
      if (toss.length != n) continue;
      final keep = hand.where((c) => !toss.contains(c)).toList();
      if (keep.length != 4) continue;
      var total = 0.0;
      for (final s in deck) {
        total += Cribbage.scoreHand(keep, s).$1;
      }
      var v = total / deck.length;
      // Rough value of the thrown cards in the crib.
      var cribV = 0.0;
      for (var i = 0; i < toss.length; i++) {
        if (Cribbage.value(toss[i]) == 5) cribV += 1.5;
        for (var j = i + 1; j < toss.length; j++) {
          if (toss[i].rank == toss[j].rank) cribV += 2;
          if (Cribbage.value(toss[i]) + Cribbage.value(toss[j]) == 15) {
            cribV += 2;
          }
          if ((toss[i].rank - toss[j].rank).abs() == 1) cribV += 0.5;
        }
      }
      v += myCrib ? cribV : -cribV;
      if (v > bestScore) {
        bestScore = v;
        bestToss = toss;
      }
    }
    return bestToss.first;
  }
}
