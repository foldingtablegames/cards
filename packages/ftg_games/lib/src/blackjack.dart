import 'dart:math';

import 'package:ftg_core/ftg_core.dart';

/// One player's hand in a round of Blackjack. A split turns one hand into
/// two, each with its own bet.
class BlackjackHand {
  final List<Card> cards;
  int bet;
  bool doubled = false;
  bool done = false;

  /// True for hands made by splitting: 21 on two cards is then just 21,
  /// not a blackjack.
  final bool fromSplit;

  BlackjackHand(this.bet, {List<Card>? cards, this.fromSplit = false})
    : cards = cards ?? [];

  int get total => Blackjack.total(cards);
  bool get soft => Blackjack.isSoft(cards);
  bool get bust => total > 21;
  bool get blackjack => !fromSplit && cards.length == 2 && total == 21;
}

/// When the shoe is shuffled (a house rule, see [Blackjack.fromOptions]).
enum BlackjackShuffle {
  /// When too few cards are left for the next round (the standard rule).
  whenLow,

  /// Before every round, with every card back in the shoe.
  everyHand,

  /// When the cut card comes out, three quarters of the way through.
  cutCard;

  String get label => switch (this) {
    whenLow => 'shuffled when low',
    everyHand => 'shuffled every hand',
    cutCard => 'shuffled at the cut card',
  };
}

/// Blackjack against a computer dealer.
///
/// Every seat plays its own hands against the dealer, who is not a seat.
/// Each player starts with [startingChips] and the game lasts [rounds]
/// hands; whoever finishes with the most chips places first. A player who
/// can't cover the smallest bet sits out the rest of the game.
///
/// Standard rules: one 52-card deck, reshuffled when it runs low; a host
/// may pick more decks and when they are shuffled ([decks], [shuffle]). The dealer
/// stands on soft 17 and checks for blackjack when showing an Ace or a
/// ten-value card. Blackjack pays 3 to 2. Double on any first two cards,
/// including after a split. Split any two cards of equal value, up to four
/// hands; split Aces take one card each. No insurance and no surrender.
class Blackjack extends CardGame {
  static const startingChips = 1000;
  static const betSizes = [10, 20, 50, 100];
  static const maxHands = 4;

  /// Shoe sizes a host may pick, and how far through the shoe the cut card
  /// sits.
  static const deckChoices = [1, 2, 4, 6, 8];
  static const penetration = 0.75;

  /// Shuffle the discards back in before a round when fewer cards than this
  /// are left for each hand at the table (the dealer's included), with
  /// at least [reshuffleBelow] in all.
  static const cardsPerHand = 6;
  static const reshuffleBelow = 20;

  final int rounds;
  final int decks;
  final BlackjackShuffle shuffle;
  final List<int> chips;
  final List<List<BlackjackHand>> hands;
  final List<Card> dealer = [];
  final List<Card> shoe = [];
  final List<Card> discards = [];

  /// This round's opening bet per seat: null while the seat hasn't bet yet,
  /// 0 for a seat sitting out.
  final List<int?> bets;
  final List<String?> lastAction;

  /// What each seat won or lost last round, shown while the next bets go in.
  final List<String?> lastResult;

  int round = 1;
  bool betting = true;
  bool holeShown = false;
  int turnSeat = 0;
  int turnHand = 0;
  bool _over = false;

  Blackjack(
    super.names, {
    super.random,
    this.rounds = 10,
    this.decks = 1,
    this.shuffle = BlackjackShuffle.whenLow,
  }) : chips = List.filled(names.length, startingChips),
       hands = List.generate(names.length, (_) => <BlackjackHand>[]),
       bets = List.filled(names.length, null),
       lastAction = List.filled(names.length, null),
       lastResult = List.filled(names.length, null) {
    if (names.isEmpty || names.length > 7) {
      throw ArgumentError('Blackjack needs 1 to 7 players');
    }
    if (!deckChoices.contains(decks)) {
      throw ArgumentError('Blackjack takes 1, 2, 4, 6 or 8 decks');
    }
    shoe.addAll(_freshShoe());
    final house = describeOptions(options);
    if (house.isNotEmpty) addLog('House rules: ${house.join(', ')}.');
    _startBetting();
  }

  /// A game with a host's house rules: `decks` (1, 2, 4, 6 or 8) and
  /// `shuffle` (a [BlackjackShuffle] name). Missing keys keep the standard
  /// rule; anything else is refused, since options can come from anyone
  /// online.
  factory Blackjack.fromOptions(
    List<String> names,
    Random random,
    Map<String, Object?> options,
  ) {
    final decks = options['decks'] ?? 1;
    final shuffle = options['shuffle'] ?? BlackjackShuffle.whenLow.name;
    if (decks is! int || !deckChoices.contains(decks)) {
      throw ArgumentError('House rules out of range');
    }
    final mode = BlackjackShuffle.values.where((m) => m.name == shuffle);
    if (mode.isEmpty) throw ArgumentError('House rules out of range');
    return Blackjack(names, random: random, decks: decks, shuffle: mode.first);
  }

  /// This game's house rules, as [Blackjack.fromOptions] takes them.
  Map<String, Object?> get options => {
    if (decks != 1) 'decks': decks,
    if (shuffle != BlackjackShuffle.whenLow) 'shuffle': shuffle.name,
  };

  /// Short names for the house rules in [options] that differ from
  /// standard, such as "6 decks" and "shuffled every hand".
  static List<String> describeOptions(Map<String, Object?> options) {
    final decks = options['decks'];
    final shuffle = BlackjackShuffle.values
        .where((m) => m.name == options['shuffle'])
        .firstOrNull;
    return [
      if (decks is int && decks != 1) '$decks decks',
      if (shuffle != null && shuffle != BlackjackShuffle.whenLow) shuffle.label,
    ];
  }

  List<Card> _freshShoe() =>
      [for (var d = 0; d < decks; d++) ...fullDeck()]..shuffle(random);

  @override
  String get gameId => 'blackjack';

  // ---- Card values ----

  static int value(Card c) => c.rank == 1 ? 11 : min(c.rank, 10);

  /// Best total for [cards], counting Aces as 11 where that doesn't bust.
  static int total(List<Card> cards) {
    var t = 0, aces = 0;
    for (final c in cards) {
      t += value(c);
      if (c.rank == 1) aces++;
    }
    while (t > 21 && aces > 0) {
      t -= 10;
      aces--;
    }
    return t;
  }

  /// True when an Ace is still counted as 11.
  static bool isSoft(List<Card> cards) {
    var hard = 0;
    var hasAce = false;
    for (final c in cards) {
      hard += c.rank == 1 ? 1 : min(c.rank, 10);
      if (c.rank == 1) hasAce = true;
    }
    return hasAce && hard + 10 <= 21;
  }

  static bool dealerHits(List<Card> cards) => total(cards) < 17;

  static const minBet = 10;

  // ---- Game flow ----

  @override
  bool get isOver => _over;

  @override
  List<int> get awaiting {
    if (_over) return const [];
    if (betting) {
      return [
        for (var i = 0; i < names.length; i++)
          if (bets[i] == null) i,
      ];
    }
    return [turnSeat];
  }

  BlackjackHand? get activeHand =>
      betting || _over ? null : hands[turnSeat][turnHand];

  @override
  List<MoveOption> moves(int seat) {
    if (_over) return const [];
    if (betting) {
      if (bets[seat] != null) return const [];
      return [
        for (final b in betSizes)
          if (b <= chips[seat]) MoveOption('bet:$b', 'Bet $b', group: 'bet'),
      ];
    }
    if (seat != turnSeat) return const [];
    final h = hands[seat][turnHand];
    return [
      const MoveOption('hit', 'Hit'),
      const MoveOption('stand', 'Stand'),
      if (h.cards.length == 2 && chips[seat] >= h.bet)
        const MoveOption('double', 'Double'),
      if (h.cards.length == 2 &&
          value(h.cards[0]) == value(h.cards[1]) &&
          hands[seat].length < maxHands &&
          chips[seat] >= h.bet)
        const MoveOption('split', 'Split'),
    ];
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final name = names[seat];
    if (moveId.startsWith('bet:')) {
      final b = int.parse(moveId.substring(4));
      bets[seat] = b;
      lastAction[seat] = 'Bet $b';
      addLog('$name bets $b.');
      if (bets.every((x) => x != null)) _deal();
      return;
    }
    final h = hands[seat][turnHand];
    switch (moveId) {
      case 'hit':
        h.cards.add(_draw());
        lastAction[seat] = 'Hit';
        if (h.bust) {
          h.done = true;
          lastAction[seat] = 'Bust';
          addLog('$name hits ${h.cards.last.label} and busts with ${h.total}.');
        } else {
          addLog('$name hits ${h.cards.last.label}: ${h.total}.');
          if (h.total == 21) h.done = true;
        }
      case 'stand':
        h.done = true;
        lastAction[seat] = 'Stood on ${h.total}';
        addLog('$name stands on ${h.total}.');
      case 'double':
        chips[seat] -= h.bet;
        h.bet *= 2;
        h.doubled = true;
        h.cards.add(_draw());
        h.done = true;
        lastAction[seat] = 'Doubled';
        addLog(
          '$name doubles to ${h.bet}, draws ${h.cards.last.label}: '
          '${h.bust ? 'bust with ${h.total}' : '${h.total}'}.',
        );
      case 'split':
        chips[seat] -= h.bet;
        final moved = h.cards.removeLast();
        final aces = moved.rank == 1;
        final first = BlackjackHand(
          h.bet,
          cards: [h.cards.single],
          fromSplit: true,
        );
        final second = BlackjackHand(h.bet, cards: [moved], fromSplit: true);
        first.cards.add(_draw());
        second.cards.add(_draw());
        hands[seat]
          ..removeAt(turnHand)
          ..insertAll(turnHand, [first, second]);
        lastAction[seat] = 'Split';
        addLog('$name splits ${Card.rankWord(moved.rank, plural: true)}.');
        for (final x in [first, second]) {
          // Split Aces get one card each; 21 stands by itself.
          if (aces || x.total == 21) x.done = true;
        }
    }
    _advance();
  }

  void _startBetting() {
    betting = true;
    for (var i = 0; i < names.length; i++) {
      bets[i] = chips[i] >= minBet ? null : 0;
    }
    if (bets.every((b) => b == 0)) {
      _over = true;
      addLog('Nobody has chips left to bet.');
      return;
    }
    addLog('Hand $round of $rounds: place your bets.');
  }

  Card _draw() {
    if (shoe.isEmpty && discards.isNotEmpty) {
      shoe.addAll(discards..shuffle(random));
      discards.clear();
      addLog('The discards were shuffled back into the deck.');
    } else if (shoe.isEmpty) {
      // Every card is on the table: another shoe keeps the round going.
      shoe.addAll(_freshShoe());
      addLog(
        decks == 1 ? 'A fresh deck was opened.' : 'A fresh shoe was opened.',
      );
    }
    return shoe.removeLast();
  }

  void _deal() {
    betting = false;
    holeShown = false;
    for (final seatHands in hands) {
      for (final h in seatHands) {
        discards.addAll(h.cards);
      }
      seatHands.clear();
    }
    discards.addAll(dealer);
    dealer.clear();
    final atTable = bets.where((b) => b! > 0).length + 1;
    final low = shoe.length < max(reshuffleBelow, cardsPerHand * atTable);
    final due = switch (shuffle) {
      BlackjackShuffle.whenLow => low,
      BlackjackShuffle.everyHand => discards.isNotEmpty,
      BlackjackShuffle.cutCard =>
        low || discards.length >= decks * 52 * penetration,
    };
    if (due) {
      shoe
        ..addAll(discards)
        ..shuffle(random);
      discards.clear();
      addLog(decks == 1 ? 'The deck was shuffled.' : 'The shoe was shuffled.');
    }
    for (var i = 0; i < names.length; i++) {
      lastResult[i] = null;
      final b = bets[i]!;
      if (b > 0) {
        chips[i] -= b;
        hands[i].add(BlackjackHand(b));
      }
    }
    for (var pass = 0; pass < 2; pass++) {
      for (final seatHands in hands) {
        if (seatHands.isNotEmpty) seatHands.first.cards.add(_draw());
      }
      dealer.add(_draw());
    }
    addLog('The dealer shows ${dealer.first.label}.');
    final up = value(dealer.first);
    if ((up == 10 || up == 11) && total(dealer) == 21) {
      holeShown = true;
      addLog('The dealer has blackjack.');
      _settle();
      return;
    }
    for (var i = 0; i < names.length; i++) {
      for (final h in hands[i]) {
        if (h.blackjack) {
          h.done = true;
          lastAction[i] = 'Blackjack!';
          addLog('${names[i]} has blackjack!');
        }
      }
    }
    turnSeat = 0;
    turnHand = 0;
    _advance();
  }

  /// Moves to the next hand that still has to act, or plays the dealer's
  /// hand when every player is done.
  void _advance() {
    for (var s = turnSeat; s < names.length; s++) {
      final start = s == turnSeat ? turnHand : 0;
      for (var h = start; h < hands[s].length; h++) {
        if (!hands[s][h].done) {
          turnSeat = s;
          turnHand = h;
          return;
        }
      }
    }
    _playDealer();
  }

  void _playDealer() {
    holeShown = true;
    addLog('The dealer turns over ${dealer[1].label}: ${total(dealer)}.');
    // The dealer only draws if someone is still in against them.
    final contested = hands.any(
      (seatHands) => seatHands.any((h) => !h.bust && !h.blackjack),
    );
    if (contested) {
      while (dealerHits(dealer)) {
        dealer.add(_draw());
        addLog('The dealer draws ${dealer.last.label}: ${total(dealer)}.');
      }
    }
    if (total(dealer) > 21) addLog('The dealer busts.');
    _settle();
  }

  void _settle() {
    final d = total(dealer);
    final dealerBj = dealer.length == 2 && d == 21;
    for (var i = 0; i < names.length; i++) {
      if (hands[i].isEmpty) continue;
      var staked = 0, back = 0;
      for (final h in hands[i]) {
        staked += h.bet;
        back += payout(h, dealerTotal: d, dealerBlackjack: dealerBj);
      }
      chips[i] += back;
      final net = back - staked;
      final bj = hands[i].any((h) => h.blackjack) && !dealerBj;
      lastResult[i] = net > 0
          ? '${bj ? 'Blackjack! ' : ''}Won $net'
          : net < 0
          ? 'Lost ${-net}'
          : 'Push';
      addLog('${names[i]}: ${lastResult[i]!.toLowerCase()}.');
    }
    if (round >= rounds) {
      _over = true;
      addLog('That was the last hand.');
      return;
    }
    round++;
    _startBetting();
  }

  /// Chips returned for [h] (its bet included) once the dealer is done.
  static int payout(
    BlackjackHand h, {
    required int dealerTotal,
    required bool dealerBlackjack,
  }) {
    if (h.bust) return 0;
    if (dealerBlackjack) return h.blackjack ? h.bet : 0;
    if (h.blackjack) return h.bet + h.bet * 3 ~/ 2;
    if (dealerTotal > 21 || h.total > dealerTotal) return h.bet * 2;
    if (h.total == dealerTotal) return h.bet;
    return 0;
  }

  @override
  List<int> get placements => CardGame.rankByScore(chips);

  // ---- What each seat sees ----

  String _handLabel(BlackjackHand h) => h.blackjack
      ? 'Blackjack'
      : h.bust
      ? 'Bust (${h.total})'
      : '${h.soft && h.total < 21 ? 'Soft ' : ''}${h.total}';

  String _chips(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }

  int _staked(int seat) => hands[seat].fold(0, (n, h) => n + h.bet);

  @override
  TableView view(int seat) {
    final ms = seat >= 0 ? moves(seat) : const <MoveOption>[];
    final dealerCards = [
      for (var i = 0; i < dealer.length; i++)
        i == 1 && !holeShown ? const CardSlot.hidden() : CardSlot(dealer[i]),
    ];
    final dealerLabel = dealer.isEmpty
        ? 'Dealer'
        : holeShown
        ? 'Dealer: ${total(dealer) > 21
              ? 'bust (${total(dealer)})'
              : dealer.length == 2 && total(dealer) == 21
              ? 'blackjack'
              : '${total(dealer)}'}'
        : 'Dealer shows ${dealer.first.label}';
    // The middle of the table shows your hands, or the acting player's
    // hands to a spectator.
    final focus = seat >= 0 ? seat : (betting || _over ? null : turnSeat);
    final focusHands = focus == null ? const <BlackjackHand>[] : hands[focus];
    String handPile(int i) {
      final h = focusHands[i];
      final who = focus == seat
          ? (focusHands.length > 1 ? 'Hand ${i + 1}' : 'Your hand')
          : (focusHands.length > 1
                ? '${names[focus!]} ${i + 1}'
                : names[focus!]);
      return '$who: ${_handLabel(h)} · bet ${h.bet}';
    }

    String status;
    final you = seat >= 0 && seat < names.length;
    if (_over) {
      final p = placements;
      final best = chips.reduce(max);
      final winners = [
        for (var i = 0; i < names.length; i++)
          if (p[i] == 0) names[i],
      ];
      status = you
          ? (names.length == 1
                ? 'Game over. You finished with ${_chips(chips[seat])} chips.'
                : p[seat] == 0
                ? 'You win with ${_chips(best)} chips!'
                : '${winners.join(' and ')} wins with ${_chips(best)} chips.')
          : '${winners.join(' and ')} wins with ${_chips(best)} chips.';
    } else if (betting) {
      final result = you && lastResult[seat] != null
          ? '${lastResult[seat]}. '
          : '';
      status = you && bets[seat] == null
          ? '${result}Hand $round of $rounds: place your bet.'
          : you && bets[seat] == 0
          ? 'You are out of chips. Waiting for the others.'
          : '${result}Waiting for bets.';
    } else if (you && seat == turnSeat) {
      final h = hands[seat][turnHand];
      final which = hands[seat].length > 1 ? 'Hand ${turnHand + 1}: ' : '';
      status =
          '$which${_handLabel(h)} against the dealer\'s '
          '${dealer.first.label}. Hit or stand?';
    } else {
      status = 'Waiting for ${names[turnSeat]}.';
    }

    final active = activeHand;
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var i = 0; i < names.length; i++)
          SeatView(
            seat: i,
            name: names[i],
            handCount: hands[i].fold(0, (n, h) => n + h.cards.length),
            detail: [
              '${_chips(chips[i])} chips',
              if (!betting && hands[i].isNotEmpty) 'Bet ${_staked(i)}',
              if (betting && lastResult[i] != null) lastResult[i]!,
            ].join('\n'),
            toAct: awaiting.contains(i),
            lastAction: lastAction[i],
          ),
      ],
      piles: [
        PileView(
          id: 'dealer',
          label: dealerLabel,
          cards: dealerCards,
          layout: PileLayout.fan,
          capacity: 5,
        ),
        for (var i = 0; i < focusHands.length; i++)
          PileView(
            id: 'hand:$i',
            label: handPile(i),
            cards: [for (final c in focusHands[i].cards) CardSlot(c)],
            layout: PileLayout.fan,
            capacity: 5,
          ),
        // Everyone else's hand by their seat: the hand they are playing,
        // or their first.
        for (var i = 0; i < names.length; i++)
          if (i != seat && hands[i].isNotEmpty)
            () {
              final k = !betting && i == turnSeat ? turnHand : 0;
              final h = hands[i][k];
              return PileView(
                id: 'seat:$i',
                label: hands[i].length > 1
                    ? 'Hand ${k + 1}/${hands[i].length}: ${_handLabel(h)}'
                    : _handLabel(h),
                cards: [for (final c in h.cards) CardSlot(c)],
                layout: PileLayout.fan,
                owner: i,
              );
            }(),
      ],
      moves: ms,
      status: status,
      log: events,
      scores: _over
          ? [
              ['Player', 'Chips'],
              for (var i = 0; i < names.length; i++)
                [names[i], _chips(chips[i])],
            ]
          : const [],
      over: _over,
      seatPileCards: 5,
      extra: {
        'round': round,
        'rounds': rounds,
        'chips': List.of(chips),
        'betting': betting,
        if (dealer.isNotEmpty) 'dealerUp': dealer.first.code,
        if (holeShown) 'dealerTotal': total(dealer),
        if (active != null && seat == turnSeat)
          'active': {
            'cards': [for (final c in active.cards) c.code],
            'total': active.total,
            'soft': active.soft,
          },
      },
    );
  }
}

/// Plays basic strategy for a dealer who stands on soft 17. Easy players
/// just hit below 17. Hard players also bet to catch up near the end.
class BlackjackBot extends Bot {
  final BotLevel level;
  const BlackjackBot([this.level = BotLevel.normal]);

  @override
  String choose(TableView view, Random rng) {
    final ids = {for (final m in view.moves) m.id};
    if (ids.any((id) => id.startsWith('bet:'))) return _bet(view, ids, rng);
    final active = view.extra['active'];
    final upCode = view.extra['dealerUp'];
    if (active is! Map || upCode is! String) return view.moves.first.id;
    final cards = [for (final c in active['cards'] as List) Card.parse('$c')];
    final up = Blackjack.value(Card.parse(upCode));
    if (level == BotLevel.easy) {
      if (rng.nextDouble() < 0.15) {
        return view.moves[rng.nextInt(view.moves.length)].id;
      }
      return Blackjack.total(cards) < 17 ? 'hit' : 'stand';
    }
    final move = basicStrategy(
      cards,
      up,
      canDouble: ids.contains('double'),
      canSplit: ids.contains('split'),
    );
    return ids.contains(move) ? move : 'stand';
  }

  String _bet(TableView view, Set<String> ids, Random rng) {
    final sizes = [
      for (final b in Blackjack.betSizes)
        if (ids.contains('bet:$b')) b,
    ];
    if (level == BotLevel.easy) {
      return 'bet:${sizes[rng.nextInt(sizes.length)]}';
    }
    var want = 20;
    if (level == BotLevel.hard) {
      final chips = [for (final c in view.extra['chips'] as List) c as int];
      final round = view.extra['round'] as int;
      final rounds = view.extra['rounds'] as int;
      final mine = chips[view.you];
      final best = chips.reduce(max);
      final others = [
        for (var i = 0; i < chips.length; i++)
          if (i != view.you) chips[i],
      ];
      final chaser = others.isEmpty ? 0 : others.reduce(max);
      if (rounds - round < 3) {
        // Behind near the end: swing big. Well ahead: protect the lead.
        if (mine < best) want = 100;
        if (others.isNotEmpty && mine - chaser > 200) want = 10;
      }
    }
    final pick = sizes.lastWhere((b) => b <= want, orElse: () => sizes.first);
    return 'bet:$pick';
  }

  /// The basic-strategy move for [cards] against a dealer showing [up]
  /// (2 to 11, Ace as 11): `hit`, `stand`, `double` or `split`.
  static String basicStrategy(
    List<Card> cards,
    int up, {
    bool canDouble = true,
    bool canSplit = true,
  }) {
    if (canSplit && cards.length == 2) {
      final v = Blackjack.value(cards[0]);
      if (v == Blackjack.value(cards[1])) {
        final split = switch (v) {
          11 || 8 => true,
          9 => up <= 9 && up != 7,
          7 || 3 || 2 => up <= 7,
          6 => up <= 6,
          4 => up == 5 || up == 6,
          _ => false,
        };
        if (split) return 'split';
      }
    }
    final t = Blackjack.total(cards);
    String dbl(String otherwise) => canDouble ? 'double' : otherwise;
    if (Blackjack.isSoft(cards)) {
      if (t >= 19) return 'stand';
      if (t == 18) {
        if (up >= 3 && up <= 6) return dbl('stand');
        return up <= 8 ? 'stand' : 'hit';
      }
      if (t == 17) return up >= 3 && up <= 6 ? dbl('hit') : 'hit';
      if (t >= 15) return up >= 4 && up <= 6 ? dbl('hit') : 'hit';
      return up >= 5 && up <= 6 ? dbl('hit') : 'hit';
    }
    if (t >= 17) return 'stand';
    if (t >= 13) return up <= 6 ? 'stand' : 'hit';
    if (t == 12) return up >= 4 && up <= 6 ? 'stand' : 'hit';
    if (t == 11) return up <= 10 ? dbl('hit') : 'hit';
    if (t == 10) return up <= 9 ? dbl('hit') : 'hit';
    if (t == 9) return up >= 3 && up <= 6 ? dbl('hit') : 'hit';
    return 'hit';
  }
}
