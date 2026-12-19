import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:gin_rummy/ai/easy_player.dart' as g;
import 'package:gin_rummy/ai/hard_player.dart' as g;
import 'package:gin_rummy/ai/player_view.dart' as g;
import 'package:gin_rummy/engine/engine.dart' as g;

/// Two-player Gin Rummy on the shared table.
///
/// The rules live in `packages/gin_rummy` ([g.GinMatch] and [g.GinHand]);
/// this class turns them into move ids and table views, so Gin Rummy gets
/// online tables, quick match, ratings and themes like every other game.
///
/// House rules come in as [g.GameRules] (from the `options` a host picks,
/// see [GinRummy.fromOptions]). Quick matches always use standard rules.
class GinRummy extends CardGame {
  final g.GameRules rules;
  late final g.GinMatch match;

  /// Seats that pressed "Next hand" after the current hand ended.
  final List<bool> _ready = [false, false];
  final List<String?> _lastAction = [null, null];

  /// The seat that gave the game up, if one did.
  int? resignedSeat;

  GinRummy(super.names, {super.random, this.rules = g.GameRules.standard}) {
    if (names.length != 2) {
      throw ArgumentError('Gin Rummy is for two players');
    }
    match = g.GinMatch(
      rules: rules,
      random: random,
      firstDealer: random.nextInt(2),
    );
    final house = describeHouseRules(rules);
    if (house.isNotEmpty) addLog('House rules: ${house.join(', ')}.');
    _announceDeal();
  }

  /// Builds a game from a host's options, which are [g.GameRules.toJson].
  factory GinRummy.fromOptions(
    List<String> names,
    Random random,
    Map<String, Object?> options,
  ) {
    final r = g.GameRules.fromJson(options.cast<String, dynamic>());
    final bonuses = [
      r.ginBonus,
      r.bigGinBonus,
      r.undercutBonus,
      r.gameBonus,
      r.boxBonus,
    ];
    // Options can come from anyone online; the engine only asserts these.
    if (r.knockLimit < 0 ||
        r.knockLimit > 10 ||
        r.targetScore < 1 ||
        r.targetScore > 10000 ||
        r.deadHandStockSize < 0 ||
        r.deadHandStockSize > 20 ||
        bonuses.any((b) => b < 0 || b > 1000)) {
      throw ArgumentError('House rules out of range');
    }
    return GinRummy(names, random: random, rules: r);
  }

  @override
  String get gameId => 'gin-rummy';

  g.GinHand get hand => match.currentHand;
  bool get _handOver => hand.isFinished;

  @override
  bool get isOver => resignedSeat != null || (_handOver && match.isOver);

  @override
  List<int> get awaiting {
    if (isOver) return const [];
    if (_handOver) {
      return [
        for (var s = 0; s < 2; s++)
          if (!_ready[s]) s,
      ];
    }
    return [hand.currentPlayer];
  }

  @override
  List<int> get placements {
    if (!isOver) return const [0, 0];
    final w = _winner;
    return [w == 0 ? 0 : 1, w == 1 ? 0 : 1];
  }

  /// Who won: the other player if someone gave up, else the match winner.
  int get _winner =>
      resignedSeat != null ? 1 - resignedSeat! : match.summary().winner;

  static Card _c(g.Card c) => Card.fromId(c.id);
  static g.Card _g(Card c) => g.Card.fromId(c.id);
  static List<Card> _cs(Iterable<g.Card> cs) => [for (final c in cs) _c(c)];
  static List<String> _codes(Iterable<g.Card> cs) => [
    for (final c in cs) c.code,
  ];

  @override
  List<MoveOption> moves(int seat) {
    if (seat < 0 || !awaiting.contains(seat)) return const [];
    if (_handOver) {
      return [const MoveOption('next', 'Next hand')];
    }
    final h = hand;
    switch (h.phase) {
      case g.HandPhase.upcardOffer:
        return [
          MoveOption(
            'take',
            'Take the ${_c(h.topDiscard!).label}',
            pile: 'discard',
          ),
          const MoveOption('pass', 'Pass'),
          const MoveOption('resign', 'Give up'),
        ];
      case g.HandPhase.draw:
        return [
          if (h.canDrawStock)
            const MoveOption('stock', 'Draw from the stock', pile: 'stock'),
          const MoveOption('resign', 'Give up'),
          if (h.canDrawDiscard)
            MoveOption(
              'discard',
              'Take the ${_c(h.topDiscard!).label}',
              pile: 'discard',
            ),
        ];
      case g.HandPhase.discard:
        final out = <MoveOption>[];
        if (h.canDeclareBigGin) {
          out.add(const MoveOption('biggin', 'Big Gin!'));
        }
        for (final c in _sorted(h.hand(seat))) {
          if (!h.legalDiscards().contains(c)) continue;
          final card = _c(c);
          if (h.canKnockWith(c)) {
            final gin = h.deadwoodAfterDiscard(c) == 0;
            out.add(
              MoveOption(
                'knock:${c.code}',
                gin
                    ? 'Go gin, discarding ${card.label}'
                    : 'Knock with ${h.deadwoodAfterDiscard(c)}, discarding ${card.label}',
                card: c.code,
              ),
            );
          }
          out.add(
            MoveOption('drop:${c.code}', 'Discard ${card.label}', card: c.code),
          );
        }
        return out..add(const MoveOption('resign', 'Give up'));
      case g.HandPhase.finished:
        return const [];
    }
  }

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    final parts = moveId.split(':');
    final h = hand;
    switch (parts[0]) {
      case 'next':
        _ready[seat] = true;
        if (_ready.every((r) => r) && !match.isOver) {
          match.nextHand();
          _ready.fillRange(0, 2, false);
          _lastAction.fillRange(0, 2, null);
          _announceDeal();
        }
        return;
      case 'resign':
        resignedSeat = seat;
        _lastAction[seat] = 'Gave up';
        addLog('${names[seat]} gave up. ${names[1 - seat]} wins the game.');
        return;
      case 'take':
        final c = _c(h.topDiscard!);
        h.takeUpcard(seat);
        _did(seat, 'Took the upcard ${c.label}');
      case 'pass':
        h.passUpcard(seat);
        _did(seat, 'Passed on the upcard');
      case 'stock':
        h.drawFromStock(seat);
        _did(seat, 'Drew from the stock');
      case 'discard':
        final c = _c(h.topDiscard!);
        h.drawFromDiscard(seat);
        _did(seat, 'Took the ${c.label}');
      case 'drop':
        final c = g.Card.parse(parts[1]);
        h.discard(seat, c);
        _did(seat, 'Discarded ${_c(c).label}');
      case 'knock':
        final c = g.Card.parse(parts[1]);
        h.knock(seat, c);
        _lastAction[seat] = h.result!.ending == g.HandEnding.gin
            ? 'Went gin'
            : 'Knocked';
      case 'biggin':
        h.declareBigGin(seat);
        _lastAction[seat] = 'Big Gin';
    }
    if (h.isFinished) {
      match.recordCurrentHand();
      addLog(_describe(h.result!));
      if (match.isOver) {
        final s = match.summary();
        addLog(
          '${names[s.winner]} wins the game, ${s.totals[s.winner]} to ${s.totals[1 - s.winner]}.',
        );
      }
    }
  }

  void _did(int seat, String what) {
    _lastAction[seat] = what;
    addLog('${names[seat]}: $what.');
  }

  void _announceDeal() {
    final h = hand;
    var line = '${names[h.dealer]} deals. Upcard ${_c(h.topDiscard!).label}.';
    if (rules.oklahoma) {
      line += h.knockLimit == 0
          ? ' Oklahoma: gin only this hand.'
          : ' Oklahoma: knock at ${h.knockLimit} or less.';
      if (h.multiplier > 1) line += ' Spade upcard: points double.';
    }
    addLog(line);
  }

  /// How a hand ended, told to [viewer] ("You went gin!") or, with -1,
  /// to everyone by name for the log.
  String _describe(g.HandResult r, [int viewer = -1]) {
    String who(int? s) => s == viewer ? 'You' : names[s ?? 0];
    String scores(int? s) =>
        '${who(s)} score${s == viewer ? '' : 's'} ${r.points}';
    final k = r.knocker;
    final w = r.winner;
    final dbl = r.points > 0 && hand.multiplier > 1 ? ' (doubled)' : '';
    return switch (r.ending) {
      g.HandEnding.deadHand => 'Dead hand: the stock ran out. No score.',
      g.HandEnding.gin => '${who(k)} went gin! ${scores(w)}$dbl.',
      g.HandEnding.bigGin => '${who(k)} got Big Gin! ${scores(w)}$dbl.',
      g.HandEnding.knock =>
        '${who(k)} knocked and score${k == viewer ? '' : 's'} ${r.points}$dbl.',
      g.HandEnding.undercut =>
        'Undercut! ${who(k)} knocked, but ${scores(w)}$dbl.',
    };
  }

  /// A hand in the order a player would hold it: melds first (as laid
  /// out), then deadwood from low to high.
  List<g.Card> _sorted(List<g.Card> cards) {
    final a = g.analyzeHand(cards, rules);
    return [for (final m in a.melds) ...m.cards, ...a.deadwood];
  }

  String _status(int seat) {
    final h = hand;
    if (isOver) {
      final w = _winner;
      final quit = resignedSeat == null
          ? ''
          : resignedSeat == seat
          ? 'You gave up. '
          : '${names[resignedSeat!]} gave up. ';
      return seat == w
          ? '${quit}You win the game!'
          : '$quit${names[w]} wins the game.';
    }
    if (_handOver) {
      final r = h.result!;
      final text = _describe(r, seat);
      if (seat >= 0 && !_ready[seat]) return text;
      return '$text Waiting for ${names[_ready.indexOf(false)]}.';
    }
    final turn = h.currentPlayer;
    final mine = seat == turn;
    final who = names[turn];
    switch (h.phase) {
      case g.HandPhase.upcardOffer:
        return mine
            ? 'Take the upcard or pass.'
            : '$who decides on the upcard.';
      case g.HandPhase.draw:
        return mine
            ? 'Draw from the stock or the discard pile.'
            : '$who is drawing.';
      case g.HandPhase.discard:
        if (!mine) return '$who is discarding.';
        final best = h
            .legalDiscards()
            .map(h.deadwoodAfterDiscard)
            .fold<int>(1 << 30, min);
        if (h.canDeclareBigGin) return 'Big Gin! All eleven cards meld.';
        if (best == 0) return 'You can go gin. Tap a card to discard.';
        if (best <= h.knockLimit) {
          return 'Discard, or knock with $best. Tap a card.';
        }
        return 'Discard a card.';
      case g.HandPhase.finished:
        return '';
    }
  }

  /// Score and hands won; for the viewer's own seat also their deadwood.
  String _detail(int s, int viewer) {
    final hands = match.handsWon[s];
    return [
      '${match.scores[s]} pts · $hands hand${hands == 1 ? '' : 's'}',
      [
        if (s == viewer && !_handOver)
          'Deadwood ${g.deadwoodValue(hand.hand(s), rules)}',
        if (s == hand.dealer) 'Dealer',
      ].join(' · '),
    ].where((l) => l.isNotEmpty).join('\n');
  }

  @override
  TableView view(int seat) {
    final h = hand;
    final result = h.result;
    final piles = <PileView>[
      PileView(
        id: 'stock',
        label: 'Stock',
        count: h.stockCount,
        cards: [if (h.stockCount > 0) const CardSlot.hidden()],
      ),
      PileView(
        id: 'discard',
        label: 'Discard',
        count: h.discardPile.length,
        cards: [if (h.topDiscard case final top?) CardSlot(_c(top))],
      ),
    ];
    if (result != null) {
      // The hand is over: lay both hands out, melds then deadwood.
      for (var s = 0; s < 2; s++) {
        final a = result.analyses[s];
        final meldCards = [for (final m in a.melds) ...m.cards];
        final whose = s == seat ? 'Your' : "${names[s]}'s";
        piles.add(
          PileView(
            id: 'melds$s',
            label: '$whose melds',
            layout: PileLayout.fan,
            cards: [for (final c in meldCards) CardSlot(_c(c))],
          ),
        );
        piles.add(
          PileView(
            id: 'deadwood$s',
            label: '$whose deadwood (${a.deadwoodValue})',
            layout: PileLayout.fan,
            cards: [for (final c in a.deadwood) CardSlot(_c(c))],
          ),
        );
      }
      if (result.layoffs.isNotEmpty) {
        piles.add(
          PileView(
            id: 'layoffs',
            label: result.defender == seat
                ? 'You laid off'
                : 'Laid off by ${names[result.defender!]}',
            layout: PileLayout.fan,
            cards: [for (final l in result.layoffs) CardSlot(_c(l.card))],
          ),
        );
      }
    }
    final mine = seat >= 0 ? h.hand(seat) : const <g.Card>[];
    final turn = !_handOver && seat == h.currentPlayer;
    return TableView(
      gameId: gameId,
      you: seat,
      seats: [
        for (var s = 0; s < 2; s++)
          SeatView(
            seat: s,
            name: names[s],
            handCount: _handOver ? 0 : h.hand(s).length,
            detail: _detail(s, seat),
            toAct: awaiting.contains(s),
            lastAction: _lastAction[s],
          ),
      ],
      hand: _handOver ? const [] : _cs(_sorted(mine)),
      piles: piles,
      moves: moves(seat),
      status: _status(seat),
      log: events,
      scores: _scores(),
      over: isOver,
      extra: {
        'gin': {
          'phase': h.phase.name,
          'rules': rules.toJson(),
          'knockLimit': h.knockLimit,
          'multiplier': h.multiplier,
          'dealer': h.dealer,
          'discardPile': _codes(h.discardPile),
          'stockCount': h.stockCount,
          'turns': h.turnsTaken,
          if (seat >= 0) ...{
            'deadwood': g.deadwoodValue(mine, rules),
            'canDrawDiscard': turn && h.canDrawDiscard,
            'canDrawStock': turn && h.canDrawStock,
            'canDeclareBigGin': turn && h.canDeclareBigGin,
            'legalDiscards': turn ? _codes(h.legalDiscards()) : const [],
            'opponentKnown': _codes(h.pickedUpBy[1 - seat]),
            'opponentDiscards': _codes(h.discardedBy[1 - seat]),
            'ownDiscards': _codes(h.discardedBy[seat]),
          },
        },
      },
    );
  }

  List<List<String>> _scores() {
    final rows = [
      ['', names[0], names[1]],
      ['Hand points', '${match.scores[0]}', '${match.scores[1]}'],
      ['Hands won', '${match.handsWon[0]}', '${match.handsWon[1]}'],
    ];
    if (isOver && match.isOver) {
      final s = match.summary();
      rows.add([
        'Hands × ${rules.boxBonus}',
        '${match.handsWon[0] * rules.boxBonus}',
        '${match.handsWon[1] * rules.boxBonus}',
      ]);
      rows.add([
        'Game bonus',
        s.winner == 0 ? '${rules.gameBonus}' : '0',
        s.winner == 1 ? '${rules.gameBonus}' : '0',
      ]);
      if (s.shutout && rules.shutoutDoubles) {
        rows.add([
          'Shutout',
          s.winner == 0 ? '×2' : '',
          s.winner == 1 ? '×2' : '',
        ]);
      }
      rows.add(['Total', '${s.totals[0]}', '${s.totals[1]}']);
    } else {
      rows.add(['Playing to', '${rules.targetScore}', '']);
    }
    return rows;
  }

  /// Rebuilds the engine's [g.PlayerView] from a table view, for bots.
  static g.PlayerView playerView(TableView v) {
    final x = (v.extra['gin'] as Map).cast<String, Object?>();
    List<g.Card> cards(String key) => [
      for (final c in x[key] as List? ?? const []) g.Card.parse(c as String),
    ];
    return g.PlayerView(
      seat: v.you,
      rules: g.GameRules.fromJson((x['rules'] as Map).cast<String, dynamic>()),
      phase: g.HandPhase.values.byName(x['phase'] as String),
      hand: [for (final c in v.hand) _g(c)],
      discardPile: cards('discardPile'),
      stockCount: x['stockCount'] as int,
      knockLimit: x['knockLimit'] as int,
      canDrawDiscard: x['canDrawDiscard'] as bool? ?? false,
      canDrawStock: x['canDrawStock'] as bool? ?? false,
      canDeclareBigGin: x['canDeclareBigGin'] as bool? ?? false,
      legalDiscards: cards('legalDiscards'),
      opponentKnownCards: cards('opponentKnown'),
      opponentDiscards: cards('opponentDiscards'),
      ownDiscards: cards('ownDiscards'),
      turnsTaken: x['turns'] as int? ?? 0,
    );
  }
}

/// Short names for every house rule that differs from standard, like
/// "Oklahoma Gin" or "knock at 7", for the game log and the room screen.
List<String> describeHouseRules(g.GameRules r) {
  const d = g.GameRules.standard;
  return [
    if (r.straightGin) 'Straight Gin',
    if (r.oklahoma) 'Oklahoma Gin',
    if (!r.straightGin && !r.oklahoma && r.knockLimit != d.knockLimit)
      'knock at ${r.knockLimit}',
    if (r.targetScore != d.targetScore) 'play to ${r.targetScore}',
    if (r.ginBonus != d.ginBonus) 'gin bonus ${r.ginBonus}',
    if (r.undercutBonus != d.undercutBonus) 'undercut bonus ${r.undercutBonus}',
    if (!r.bigGinAllowed) 'no Big Gin',
    if (r.bigGinAllowed && r.bigGinBonus != d.bigGinBonus)
      'Big Gin bonus ${r.bigGinBonus}',
    if (r.gameBonus != d.gameBonus) 'game bonus ${r.gameBonus}',
    if (r.boxBonus != d.boxBonus) '${r.boxBonus} per hand won',
    if (!r.shutoutDoubles) 'shutouts not doubled',
    if (!r.layoffsAllowed) 'no lay-offs',
    if (r.aceHighRuns) 'Ace high in runs',
    if (r.roundTheCorner) 'round the corner',
    if (!r.noImmediateDiscardOfPickup) 'may discard the pickup',
    if (r.deadHandStockSize != d.deadHandStockSize)
      'dead hand at ${r.deadHandStockSize} cards',
    if (r.dealerRotation == g.DealerRotation.winnerDeals) 'winner deals',
    if (r.dealerRotation == g.DealerRotation.loserDeals) 'loser deals',
  ];
}

/// [describeHouseRules] for a host's options ([g.GameRules.toJson]).
List<String> describeGinOptions(Map<String, Object?> options) =>
    describeHouseRules(g.GameRules.fromJson(options.cast<String, dynamic>()));

/// Gin Rummy's own computer players, playing from the table view.
///
/// Easy is the engine's easy player; Normal is the same without its
/// careless discards; Hard is the engine's hard player, which remembers
/// what you pick up and throw away.
class GinRummyBot extends Bot {
  final BotLevel level;
  const GinRummyBot([this.level = BotLevel.normal]);

  @override
  String choose(TableView view, Random rng) {
    if (view.moves.length == 1) return view.moves.single.id;
    final player = switch (level) {
      BotLevel.easy => g.EasyPlayer(random: rng),
      BotLevel.normal => g.EasyPlayer(random: rng, carelessness: 0),
      BotLevel.hard => g.HardPlayer(random: rng),
    };
    final move = player.chooseMove(GinRummy.playerView(view));
    final id = switch (move) {
      g.TakeUpcard() => 'take',
      g.PassUpcard() => 'pass',
      g.DrawStock() => 'stock',
      g.DrawDiscard() => 'discard',
      g.Discard(:final card) => 'drop:${card.code}',
      g.Knock(:final card) => 'knock:${card.code}',
      g.DeclareBigGin() => 'biggin',
    };
    // The engine's players only pick legal moves, but never hand the table
    // something it can't play.
    if (view.moves.any((m) => m.id == id)) return id;
    return view.moves.firstWhere((m) => m.id != 'resign').id;
  }
}
