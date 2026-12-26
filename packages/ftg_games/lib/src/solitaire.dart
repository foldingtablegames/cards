import 'dart:math';

import 'package:ftg_core/ftg_core.dart';

enum PileKind { stock, waste, foundation, cell, tableau, pyramid }

/// One pile in a Solitaire layout. The bottom [faceDown] cards are face down.
class SolitairePile {
  final String id;
  final PileKind kind;
  final List<Card> cards = [];
  int faceDown = 0;

  SolitairePile(this.id, this.kind);

  Card? get top => cards.isEmpty ? null : cards.last;
  bool get isEmpty => cards.isEmpty;
  bool isFaceUp(int i) => i >= faceDown;
}

/// Shared rules for the patience games: piles, moving runs of cards,
/// undo, scoring, the clock, and the [TableView] the Solitaire board draws.
///
/// Moves are `m:<from>:<index>:<to>` (move the cards from [index] up in
/// pile [from] onto pile [to]), plus game-specific ones such as `draw`.
/// Every variant also has `undo`, `finish` (send everything home once the
/// game is won in all but name) and `resign`.
abstract class SolitaireGame extends CardGame {
  final List<SolitairePile> piles = [];
  final DateTime Function() clock;
  late final DateTime startedAt;
  DateTime? finishedAt;
  int score = 0;
  int moveCount = 0;
  bool resigned = false;
  final List<_Snapshot> _history = [];

  SolitaireGame(List<String> names, {super.random, DateTime Function()? clock})
    : clock = clock ?? DateTime.now,
      super(names.take(1).toList()) {
    startedAt = this.clock();
  }

  /// The catalog id of this variant (`klondike-1`, `spider-2`, ...).
  @override
  String get gameId;

  SolitairePile pile(String id) => piles.firstWhere((p) => p.id == id);
  Iterable<SolitairePile> ofKind(PileKind k) => piles.where((p) => p.kind == k);

  bool get won;

  @override
  bool get isOver => won || resigned;

  @override
  List<int> get awaiting => isOver ? const [] : const [0];

  @override
  List<int> get placements => const [0];

  int get seconds => (finishedAt ?? clock()).difference(startedAt).inSeconds;

  // ---- Rules each variant defines ----

  /// Can the cards from [index] to the top of [p] be picked up together?
  bool canPick(SolitairePile p, int index);

  /// Can [run] be dropped on [dest]? [from] is where it comes from.
  bool canDrop(List<Card> run, SolitairePile from, SolitairePile dest);

  /// Extra moves (draw, deal) the variant offers now.
  List<MoveOption> extraMoves() => const [];

  /// Plays a variant move that isn't a card move. Returns false if unknown.
  bool playExtra(String id) => false;

  /// Points for moving [n] cards from [from] to [to].
  int pointsFor(SolitairePile from, SolitairePile to, int n) => 0;

  /// Called after every move (flip cards, clear finished runs...).
  void afterMove() {}

  /// Final score for the high-score table, or null if not won.
  int? get finalScore;

  /// True when nothing is hidden and the game can be finished automatically.
  bool get canFinish;

  // ---- Moves ----

  @override
  List<MoveOption> moves(int seat) {
    if (isOver || seat != 0) return const [];
    final out = <MoveOption>[];
    for (final from in piles) {
      if (from.kind == PileKind.stock) continue;
      for (var i = from.faceDown; i < from.cards.length; i++) {
        if (!canPick(from, i)) continue;
        final run = from.cards.sublist(i);
        for (final to in piles) {
          if (identical(to, from)) continue;
          if (!canDrop(run, from, to)) continue;
          out.add(
            MoveOption(
              'm:${from.id}:$i:${to.id}',
              'Move ${run.first.label}${run.length > 1 ? ' (+${run.length - 1})' : ''} to ${_name(to)}',
              pile: from.id,
              index: i,
              target: to.id,
            ),
          );
        }
      }
    }
    out.addAll(extraMoves());
    if (canFinish) out.add(const MoveOption('finish', 'Finish'));
    if (_history.isNotEmpty) out.add(const MoveOption('undo', 'Undo'));
    out.add(const MoveOption('resign', 'Give up'));
    return out;
  }

  String _name(SolitairePile p) => switch (p.kind) {
    PileKind.foundation => 'foundation',
    PileKind.cell => 'free cell',
    PileKind.tableau => p.isEmpty ? 'empty column' : p.top!.label,
    _ => p.id,
  };

  @override
  void play(int seat, String moveId) {
    requireMove(seat, moveId);
    if (moveId == 'resign') {
      resigned = true;
      finishedAt = clock();
      addLog('You gave up.');
      return;
    }
    if (moveId == 'undo') {
      _history.removeLast().restore(this);
      moveCount++;
      onUndo();
      return;
    }
    _history.add(_Snapshot(this));
    if (_history.length > 500) _history.removeAt(0);
    if (moveId == 'finish') {
      _finish();
    } else if (moveId.startsWith('m:')) {
      final p = moveId.split(':');
      moveCards(pile(p[1]), int.parse(p[2]), pile(p[3]));
    } else if (!playExtra(moveId)) {
      throw IllegalMove('Unknown move $moveId');
    }
    moveCount++;
    afterMove();
    if (won) {
      finishedAt ??= clock();
      addLog('You won in $moveCount moves and ${seconds}s!');
    }
  }

  /// Hook for a variant's undo penalty.
  void onUndo() {}

  /// Variant state that undo must restore along with the cards.
  Map<String, Object?> saveExtra() => const {};
  void loadExtra(Map<String, Object?> e) {}

  void moveCards(SolitairePile from, int index, SolitairePile to) {
    final run = from.cards.sublist(index);
    from.cards.removeRange(index, from.cards.length);
    to.cards.addAll(run);
    score += pointsFor(from, to, run.length);
  }

  /// Turns the top card of every tableau pile face up.
  void flipTops({int points = 0}) {
    for (final t in ofKind(PileKind.tableau)) {
      if (t.cards.isNotEmpty && t.faceDown >= t.cards.length) {
        t.faceDown = t.cards.length - 1;
        score += points;
      }
    }
  }

  /// Plays every card to the foundations, lowest first.
  void _finish() {
    final foundations = ofKind(PileKind.foundation).toList();
    var moved = true;
    while (moved) {
      moved = false;
      for (final from in piles) {
        if (from.isEmpty || from.kind == PileKind.foundation) continue;
        for (final f in foundations) {
          if (canDrop([from.top!], from, f)) {
            moveCards(from, from.cards.length - 1, f);
            moved = true;
            break;
          }
        }
      }
    }
  }

  @override
  int? highScore(int seat) => finalScore;

  // ---- View ----

  @override
  TableView view(int seat) {
    final status = won
        ? 'You won! Score $finalScore'
        : isOver
        ? (finalScore == null ? 'Game over.' : 'Game over. Score $finalScore')
        : 'Score $score · Moves $moveCount';
    return TableView(
      gameId: gameId,
      you: 0,
      seats: [
        SeatView(seat: 0, name: names[0], handCount: 0, detail: 'Score $score'),
      ],
      piles: [
        for (final p in piles)
          PileView(
            id: p.id,
            label: p.kind.name,
            layout: p.kind == PileKind.tableau
                ? PileLayout.fan
                : PileLayout.stack,
            count: p.cards.length,
            cards: [
              for (var i = 0; i < p.cards.length; i++)
                p.isFaceUp(i) && p.kind != PileKind.stock
                    ? CardSlot(p.cards[i])
                    : const CardSlot.hidden(),
            ],
          ),
      ],
      moves: moves(seat),
      status: status,
      log: events,
      scores: [
        ['Score', 'Moves', 'Time'],
        ['${finalScore ?? score}', '$moveCount', _clock(seconds)],
      ],
      over: isOver,
      extra: {
        'solitaire': true,
        'score': score,
        'moves': moveCount,
        'startedAt': startedAt.millisecondsSinceEpoch,
        if (finishedAt != null)
          'finishedAt': finishedAt!.millisecondsSinceEpoch,
        'won': won,
        ...viewExtra(),
      },
    );
  }

  Map<String, Object?> viewExtra() => const {};

  static String _clock(int s) =>
      '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  static bool alternating(List<Card> run) {
    for (var i = 1; i < run.length; i++) {
      if (run[i].suit.isRed == run[i - 1].suit.isRed) return false;
      if (run[i].rank != run[i - 1].rank - 1) return false;
    }
    return true;
  }

  bool foundationAccepts(List<Card> run, SolitairePile f) {
    if (run.length != 1) return false;
    final c = run.single;
    final top = f.top;
    return top == null
        ? c.rank == 1
        : top.suit == c.suit && c.rank == top.rank + 1;
  }
}

class _Snapshot {
  final List<List<Card>> cards;
  final List<int> faceDown;
  final int score;
  final Map<String, Object?> extra;

  _Snapshot(SolitaireGame g)
    : cards = [for (final p in g.piles) List.of(p.cards)],
      faceDown = [for (final p in g.piles) p.faceDown],
      score = g.score,
      extra = g.saveExtra();

  void restore(SolitaireGame g) {
    for (var i = 0; i < g.piles.length; i++) {
      g.piles[i].cards
        ..clear()
        ..addAll(cards[i]);
      g.piles[i].faceDown = faceDown[i];
    }
    g.score = score;
    g.loadExtra(extra);
  }
}

// ---------------------------------------------------------------------------

/// Klondike: seven columns, build down in alternating colours, Kings to
/// empty columns, foundations up by suit from the Ace. Turn [draw] cards
/// from the stock at a time; the waste can be turned over again.
///
/// Scoring follows the classic Windows rules: +5 waste to column, +10 to a
/// foundation, +5 turning over a column card, -15 foundation back to a
/// column, -100 (draw 1) or -20 (draw 3) to turn the waste over again,
/// -5 per undo, and a time bonus of 700,000 / seconds for a win over 30s.
class Klondike extends SolitaireGame {
  final int draw;
  int passes = 0;

  Klondike(super.names, {this.draw = 1, super.random, super.clock}) {
    piles.add(SolitairePile('stock', PileKind.stock));
    piles.add(SolitairePile('waste', PileKind.waste));
    for (var i = 0; i < 4; i++) {
      piles.add(SolitairePile('f$i', PileKind.foundation));
    }
    final deck = shuffledDeck(random);
    for (var i = 0; i < 7; i++) {
      final t = SolitairePile('t$i', PileKind.tableau);
      t.cards.addAll(deck.sublist(deck.length - i - 1));
      deck.removeRange(deck.length - i - 1, deck.length);
      t.faceDown = i;
      piles.add(t);
    }
    pile('stock').cards.addAll(deck);
    pile('stock').faceDown = deck.length;
  }

  @override
  String get gameId => 'klondike-$draw';

  @override
  bool get won =>
      ofKind(PileKind.foundation).every((f) => f.cards.length == 13);

  @override
  bool canPick(SolitairePile p, int index) => switch (p.kind) {
    PileKind.waste || PileKind.foundation => index == p.cards.length - 1,
    PileKind.tableau => SolitaireGame.alternating(p.cards.sublist(index)),
    _ => false,
  };

  @override
  bool canDrop(List<Card> run, SolitairePile from, SolitairePile dest) {
    switch (dest.kind) {
      case PileKind.foundation:
        return foundationAccepts(run, dest);
      case PileKind.tableau:
        final top = dest.top;
        if (top == null) return run.first.rank == 13;
        return top.suit.isRed != run.first.suit.isRed &&
            top.rank == run.first.rank + 1;
      default:
        return false;
    }
  }

  @override
  List<MoveOption> extraMoves() {
    final stock = pile('stock'), waste = pile('waste');
    return [
      if (stock.cards.isNotEmpty)
        MoveOption(
          'draw',
          draw == 1 ? 'Turn a card' : 'Turn three cards',
          pile: 'stock',
        )
      else if (waste.cards.isNotEmpty)
        const MoveOption('recycle', 'Turn the waste over', pile: 'stock'),
    ];
  }

  @override
  bool playExtra(String id) {
    final stock = pile('stock'), waste = pile('waste');
    if (id == 'draw') {
      for (var i = 0; i < draw && stock.cards.isNotEmpty; i++) {
        waste.cards.add(stock.cards.removeLast());
      }
      stock.faceDown = stock.cards.length;
      return true;
    }
    if (id == 'recycle') {
      stock.cards.addAll(waste.cards.reversed);
      waste.cards.clear();
      stock.faceDown = stock.cards.length;
      passes++;
      score = max(0, score - (draw == 1 ? 100 : 20));
      return true;
    }
    return false;
  }

  @override
  int pointsFor(SolitairePile from, SolitairePile to, int n) {
    if (to.kind == PileKind.foundation) return 10;
    if (from.kind == PileKind.waste && to.kind == PileKind.tableau) return 5;
    if (from.kind == PileKind.foundation) return -15;
    return 0;
  }

  @override
  void afterMove() {
    flipTops(points: 5);
    if (score < 0) score = 0;
  }

  @override
  void onUndo() => score = max(0, score - 5);

  @override
  Map<String, Object?> saveExtra() => {'passes': passes};

  @override
  void loadExtra(Map<String, Object?> e) => passes = e['passes'] as int;

  @override
  bool get canFinish =>
      !won &&
      pile('stock').isEmpty &&
      pile('waste').isEmpty &&
      ofKind(PileKind.tableau).every((t) => t.faceDown == 0);

  @override
  int? get finalScore {
    if (!won) return null;
    final s = seconds;
    return score + (s >= 30 ? 700000 ~/ s : 0);
  }

  @override
  Map<String, Object?> viewExtra() => {'variant': 'klondike', 'draw': draw};
}

// ---------------------------------------------------------------------------

/// FreeCell: all 52 cards face up in eight columns, four free cells that
/// hold one card each. Build down in alternating colours; any card may go
/// to an empty column. You can move as many cards at once as free cells
/// and empty columns would let you move one by one.
///
/// Score for a win: 10,000 minus 10 per move and 2 per second, at least 0.
class FreeCell extends SolitaireGame {
  FreeCell(super.names, {super.random, super.clock}) {
    for (var i = 0; i < 4; i++) {
      piles.add(SolitairePile('c$i', PileKind.cell));
    }
    for (var i = 0; i < 4; i++) {
      piles.add(SolitairePile('f$i', PileKind.foundation));
    }
    final cols = [
      for (var i = 0; i < 8; i++) SolitairePile('t$i', PileKind.tableau),
    ];
    final deck = shuffledDeck(random);
    for (var i = 0; i < 52; i++) {
      cols[i % 8].cards.add(deck[i]);
    }
    piles.addAll(cols);
  }

  @override
  String get gameId => 'freecell';

  @override
  bool get won =>
      ofKind(PileKind.foundation).every((f) => f.cards.length == 13);

  int get _freeCells => ofKind(PileKind.cell).where((c) => c.isEmpty).length;
  int get _emptyColumns =>
      ofKind(PileKind.tableau).where((c) => c.isEmpty).length;

  int maxRun({required bool toEmptyColumn}) =>
      (_freeCells + 1) * (1 << (_emptyColumns - (toEmptyColumn ? 1 : 0)));

  @override
  bool canPick(SolitairePile p, int index) => switch (p.kind) {
    PileKind.cell || PileKind.foundation => index == p.cards.length - 1,
    PileKind.tableau => SolitaireGame.alternating(p.cards.sublist(index)),
    _ => false,
  };

  @override
  bool canDrop(List<Card> run, SolitairePile from, SolitairePile dest) {
    switch (dest.kind) {
      case PileKind.foundation:
        return foundationAccepts(run, dest);
      case PileKind.cell:
        return dest.isEmpty && run.length == 1;
      case PileKind.tableau:
        final top = dest.top;
        if (run.length > maxRun(toEmptyColumn: top == null)) return false;
        if (top == null) return true;
        return top.suit.isRed != run.first.suit.isRed &&
            top.rank == run.first.rank + 1;
      default:
        return false;
    }
  }

  @override
  bool get canFinish {
    if (won) return false;
    // Every column in order (each card lower than the one beneath it).
    for (final t in ofKind(PileKind.tableau)) {
      for (var i = 1; i < t.cards.length; i++) {
        if (t.cards[i].rank > t.cards[i - 1].rank) return false;
      }
    }
    return true;
  }

  @override
  int? get finalScore =>
      won ? max(0, 10000 - 10 * moveCount - 2 * seconds) : null;

  @override
  Map<String, Object?> viewExtra() => {'variant': 'freecell'};
}

// ---------------------------------------------------------------------------

/// Spider: two decks in ten columns. Build down regardless of suit, but
/// only runs of one suit move together. A full King-to-Ace run of one suit
/// is cleared. Deal ten more cards (one per column) from the stock when no
/// column is empty. [suits] is 1, 2 or 4.
///
/// Scoring: start at 500, -1 per move, +100 per cleared run.
class Spider extends SolitaireGame {
  final int suits;
  int completed = 0;

  Spider(super.names, {this.suits = 1, super.random, super.clock}) {
    final suitList = switch (suits) {
      1 => [Suit.spades],
      2 => [Suit.spades, Suit.hearts],
      _ => Suit.values,
    };
    final deck = <Card>[
      for (var copy = 0; copy < 8 ~/ suitList.length; copy++)
        for (final s in suitList)
          for (var r = 1; r <= 13; r++) Card(r, s),
    ]..shuffle(random);
    piles.add(SolitairePile('stock', PileKind.stock));
    piles.add(SolitairePile('done', PileKind.foundation));
    for (var i = 0; i < 10; i++) {
      final n = i < 4 ? 6 : 5;
      final t = SolitairePile('t$i', PileKind.tableau)
        ..cards.addAll(deck.sublist(deck.length - n))
        ..faceDown = n - 1;
      deck.removeRange(deck.length - n, deck.length);
      piles.add(t);
    }
    pile('stock').cards.addAll(deck);
    pile('stock').faceDown = deck.length;
    score = 500;
  }

  @override
  String get gameId => 'spider-$suits';

  @override
  bool get won => completed == 8;

  static bool sameSuitRun(List<Card> run) {
    for (var i = 1; i < run.length; i++) {
      if (run[i].suit != run[0].suit || run[i].rank != run[i - 1].rank - 1) {
        return false;
      }
    }
    return true;
  }

  @override
  bool canPick(SolitairePile p, int index) =>
      p.kind == PileKind.tableau && sameSuitRun(p.cards.sublist(index));

  @override
  bool canDrop(List<Card> run, SolitairePile from, SolitairePile dest) {
    if (dest.kind != PileKind.tableau) return false;
    final top = dest.top;
    return top == null || top.rank == run.first.rank + 1;
  }

  @override
  List<MoveOption> extraMoves() => [
    if (pile('stock').cards.isNotEmpty &&
        ofKind(PileKind.tableau).every((t) => t.cards.isNotEmpty))
      const MoveOption('deal', 'Deal a row', pile: 'stock'),
  ];

  @override
  bool playExtra(String id) {
    if (id != 'deal') return false;
    final stock = pile('stock');
    for (final t in ofKind(PileKind.tableau)) {
      t.cards.add(stock.cards.removeLast());
    }
    stock.faceDown = stock.cards.length;
    return true;
  }

  @override
  void afterMove() {
    score--;
    for (final t in ofKind(PileKind.tableau)) {
      final n = t.cards.length;
      if (n - t.faceDown >= 13 && n >= 13) {
        final run = t.cards.sublist(n - 13);
        if (run.first.rank == 13 && sameSuitRun(run)) {
          t.cards.removeRange(n - 13, n);
          pile('done').cards.add(run.first);
          completed++;
          score += 100;
          addLog('Cleared a run of ${run.first.suit.plural}.');
        }
      }
    }
    flipTops();
  }

  @override
  void onUndo() => score--;

  @override
  Map<String, Object?> saveExtra() => {'completed': completed};

  @override
  void loadExtra(Map<String, Object?> e) => completed = e['completed'] as int;

  @override
  bool get canFinish => false;

  @override
  int? get finalScore => won ? max(0, score) : null;

  @override
  Map<String, Object?> viewExtra() => {
    'variant': 'spider',
    'suits': suits,
    'completed': completed,
  };
}

// ---------------------------------------------------------------------------

/// Yukon: Klondike's layout with every card dealt and no stock. Any face-up
/// card can be moved with the cards on top of it, whatever their order, as
/// long as it goes on a card one higher of the other colour; only Kings go
/// to empty columns. Foundations build up by suit from the Ace.
///
/// Scoring follows Klondike: +10 to a foundation, +5 turning over a column
/// card, -15 back from a foundation, -5 per undo, and a time bonus of
/// 700,000 / seconds for a win over 30s.
class Yukon extends SolitaireGame {
  Yukon(super.names, {super.random, super.clock}) {
    for (var i = 0; i < 4; i++) {
      piles.add(SolitairePile('f$i', PileKind.foundation));
    }
    final deck = shuffledDeck(random);
    // One card in the first column; then i face down and five face up.
    for (var i = 0; i < 7; i++) {
      final n = i == 0 ? 1 : i + 5;
      final t = SolitairePile('t$i', PileKind.tableau)
        ..cards.addAll(deck.sublist(deck.length - n))
        ..faceDown = i;
      deck.removeRange(deck.length - n, deck.length);
      piles.add(t);
    }
  }

  @override
  String get gameId => 'yukon';

  @override
  bool get won =>
      ofKind(PileKind.foundation).every((f) => f.cards.length == 13);

  @override
  bool canPick(SolitairePile p, int index) => switch (p.kind) {
    PileKind.foundation => index == p.cards.length - 1,
    PileKind.tableau => p.isFaceUp(index),
    _ => false,
  };

  @override
  bool canDrop(List<Card> run, SolitairePile from, SolitairePile dest) {
    switch (dest.kind) {
      case PileKind.foundation:
        return foundationAccepts(run, dest);
      case PileKind.tableau:
        final top = dest.top;
        if (top == null) return run.first.rank == 13;
        return top.suit.isRed != run.first.suit.isRed &&
            top.rank == run.first.rank + 1;
      default:
        return false;
    }
  }

  @override
  int pointsFor(SolitairePile from, SolitairePile to, int n) {
    if (to.kind == PileKind.foundation) return 10;
    if (from.kind == PileKind.foundation) return -15;
    return 0;
  }

  @override
  void afterMove() {
    flipTops(points: 5);
    if (score < 0) score = 0;
  }

  @override
  void onUndo() => score = max(0, score - 5);

  @override
  bool get canFinish =>
      !won && ofKind(PileKind.tableau).every((t) => t.faceDown == 0);

  @override
  int? get finalScore {
    if (!won) return null;
    final s = seconds;
    return score + (s >= 30 ? 700000 ~/ s : 0);
  }

  @override
  Map<String, Object?> viewExtra() => {'variant': 'yukon'};
}

// ---------------------------------------------------------------------------

/// Golf: seven columns of five cards, all face up, and a 17-card stock.
/// Play the top card of any column onto the waste if it is one higher or
/// one lower than the waste's top card (Aces and Kings don't wrap), or turn
/// the next stock card onto the waste. Clear all 35 column cards to win.
///
/// Scoring: one point for each card cleared from the columns, and five for
/// each card still in the stock when the columns are cleared. The deal ends
/// when the stock is empty and no column card can be played; its score
/// still goes on the high-score table.
class Golf extends SolitaireGame {
  Golf(super.names, {super.random, super.clock}) {
    piles.add(SolitairePile('stock', PileKind.stock));
    piles.add(SolitairePile('waste', PileKind.waste));
    final deck = shuffledDeck(random);
    for (var i = 0; i < 7; i++) {
      piles.add(
        SolitairePile('t$i', PileKind.tableau)
          ..cards.addAll(deck.sublist(deck.length - 5)),
      );
      deck.removeRange(deck.length - 5, deck.length);
    }
    pile('waste').cards.add(deck.removeLast());
    pile('stock').cards.addAll(deck);
    pile('stock').faceDown = deck.length;
  }

  @override
  String get gameId => 'golf-solitaire';

  int get _left =>
      ofKind(PileKind.tableau).fold(0, (n, t) => n + t.cards.length);

  @override
  bool get won => _left == 0;

  /// No column card can be played and the stock is empty.
  bool get stuck =>
      !won &&
      pile('stock').isEmpty &&
      !ofKind(
        PileKind.tableau,
      ).any((t) => t.top != null && _fits(t.top!, pile('waste').top));

  @override
  bool get isOver => won || resigned || stuck;

  static bool _fits(Card c, Card? onto) =>
      onto == null || (c.rank - onto.rank).abs() == 1;

  @override
  bool canPick(SolitairePile p, int index) =>
      p.kind == PileKind.tableau && index == p.cards.length - 1;

  @override
  bool canDrop(List<Card> run, SolitairePile from, SolitairePile dest) =>
      dest.kind == PileKind.waste &&
      from.kind == PileKind.tableau &&
      run.length == 1 &&
      _fits(run.single, dest.top);

  @override
  int pointsFor(SolitairePile from, SolitairePile to, int n) =>
      to.kind == PileKind.waste ? n : 0;

  @override
  List<MoveOption> extraMoves() => [
    if (pile('stock').cards.isNotEmpty)
      const MoveOption('draw', 'Turn a card', pile: 'stock'),
  ];

  @override
  bool playExtra(String id) {
    if (id != 'draw') return false;
    final stock = pile('stock');
    pile('waste').cards.add(stock.cards.removeLast());
    stock.faceDown = stock.cards.length;
    return true;
  }

  @override
  void afterMove() {
    if (won) {
      score += 5 * pile('stock').cards.length;
    } else if (stuck) {
      finishedAt ??= clock();
      addLog('No more moves: $_left cards left.');
    }
  }

  @override
  bool get canFinish => false;

  @override
  int? get finalScore => resigned || !isOver ? null : score;

  @override
  Map<String, Object?> viewExtra() => {'variant': 'golf', 'left': _left};
}

// ---------------------------------------------------------------------------

/// Pyramid: 28 cards in a pyramid of seven rows, each row overlapping the
/// one above, and a 24-card stock. Remove pairs of uncovered cards that add
/// up to 13 (Jacks count 11, Queens 12) by dropping one on the other, and
/// Kings on their own; the top of the waste can pair too. A card is
/// uncovered once both cards overlapping it are gone. Turn the stock one
/// card at a time, through it three times in all. Clear the pyramid to win.
///
/// Scoring: five points for each card removed, and a bonus for a win of
/// 500 less a point per second, at least 0.
class Pyramid extends SolitaireGame {
  static const rows = 7;
  static const size = rows * (rows + 1) ~/ 2;
  static const passesAllowed = 3;
  int passes = 1;

  Pyramid(super.names, {super.random, super.clock}) {
    piles.add(SolitairePile('stock', PileKind.stock));
    piles.add(SolitairePile('waste', PileKind.waste));
    piles.add(SolitairePile('done', PileKind.foundation));
    final deck = shuffledDeck(random);
    for (var k = 0; k < size; k++) {
      piles.add(SolitairePile('p$k', PileKind.pyramid)..cards.add(deck[k]));
    }
    pile('stock').cards.addAll(deck.sublist(size));
    pile('stock').faceDown = deck.length - size;
  }

  @override
  String get gameId => 'pyramid';

  /// Row and position in the row of pyramid place [k].
  static (int, int) place(int k) {
    var r = 0;
    while ((r + 1) * (r + 2) ~/ 2 <= k) {
      r++;
    }
    return (r, k - r * (r + 1) ~/ 2);
  }

  /// The two places overlapping place [k], or none on the bottom row.
  static List<int> coveredBy(int k) {
    final (r, j) = place(k);
    if (r == rows - 1) return const [];
    final below = (r + 1) * (r + 2) ~/ 2 + j;
    return [below, below + 1];
  }

  bool uncovered(SolitairePile p) {
    if (p.kind != PileKind.pyramid) return true;
    final k = int.parse(p.id.substring(1));
    return coveredBy(k).every((b) => pile('p$b').isEmpty);
  }

  @override
  bool get won => ofKind(PileKind.pyramid).every((p) => p.isEmpty);

  @override
  bool canPick(SolitairePile p, int index) => switch (p.kind) {
    PileKind.pyramid => p.cards.isNotEmpty && uncovered(p),
    PileKind.waste => index == p.cards.length - 1,
    _ => false,
  };

  @override
  bool canDrop(List<Card> run, SolitairePile from, SolitairePile dest) {
    if (run.length != 1) return false;
    final c = run.single;
    if (dest.kind == PileKind.foundation) return c.rank == 13;
    if (dest.kind != PileKind.pyramid && dest.kind != PileKind.waste) {
      return false;
    }
    final top = dest.top;
    return top != null &&
        canPick(dest, dest.cards.length - 1) &&
        c.rank + top.rank == 13;
  }

  @override
  void moveCards(SolitairePile from, int index, SolitairePile to) {
    final done = pile('done');
    done.cards.add(from.cards.removeLast());
    if (to.kind != PileKind.foundation) done.cards.add(to.cards.removeLast());
    score += 5 * (to.kind == PileKind.foundation ? 1 : 2);
  }

  /// No pair or King can be played and the stock can't be turned again.
  bool get stuck {
    if (won || extraMoves().isNotEmpty) return false;
    for (final from in piles) {
      final top = from.cards.length - 1;
      if (top < 0 || !canPick(from, top)) continue;
      for (final to in piles) {
        if (!identical(to, from) && canDrop([from.top!], from, to)) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  bool get isOver => won || resigned || stuck;

  @override
  List<MoveOption> extraMoves() {
    final stock = pile('stock'), waste = pile('waste');
    return [
      if (stock.cards.isNotEmpty)
        const MoveOption('draw', 'Turn a card', pile: 'stock')
      else if (waste.cards.isNotEmpty && passes < passesAllowed)
        const MoveOption('recycle', 'Turn the waste over', pile: 'stock'),
    ];
  }

  @override
  bool playExtra(String id) {
    final stock = pile('stock'), waste = pile('waste');
    if (id == 'draw') {
      waste.cards.add(stock.cards.removeLast());
      stock.faceDown = stock.cards.length;
      return true;
    }
    if (id == 'recycle') {
      stock.cards.addAll(waste.cards.reversed);
      waste.cards.clear();
      stock.faceDown = stock.cards.length;
      passes++;
      return true;
    }
    return false;
  }

  @override
  void afterMove() {
    if (!won && stuck) {
      finishedAt ??= clock();
      addLog('No more moves.');
    }
  }

  @override
  Map<String, Object?> saveExtra() => {'passes': passes};

  @override
  void loadExtra(Map<String, Object?> e) => passes = e['passes'] as int;

  @override
  bool get canFinish => false;

  @override
  int? get finalScore => won ? score + max(0, 500 - seconds) : null;

  @override
  Map<String, Object?> viewExtra() => {
    'variant': 'pyramid',
    'passes': passes,
    'passesAllowed': passesAllowed,
  };
}

// ---------------------------------------------------------------------------

/// A simple greedy player, used for tests and demos: foundations first,
/// then moves that uncover a card, then the stock. Gives up when it stops
/// making progress.
class SolitaireBot extends Bot {
  const SolitaireBot();

  @override
  String choose(TableView view, Random rng) {
    final moves = view.moves;
    if (moves.any((m) => m.id == 'finish')) return 'finish';
    final moveCount = view.extra['moves'] as int? ?? 0;
    if (moveCount > 400) return 'resign';
    int hiddenUnder(MoveOption m) {
      final p = view.pile(m.pile!);
      if (p == null || m.index == null || m.index == 0) return 0;
      return p.cards[m.index! - 1].faceUp ? 0 : 1;
    }

    double score(MoveOption m) {
      if (m.target == null) {
        return switch (m.id) {
          'draw' || 'deal' => 1,
          'recycle' => 0.5,
          _ => -100,
        };
      }
      final to = view.pile(m.target!)!;
      final from = view.pile(m.pile!)!;
      var s = 0.0;
      if (to.label == 'foundation') s += 10;
      if (from.label == 'foundation') s -= 20;
      s += 6 * hiddenUnder(m);
      if (to.cards.isEmpty && to.label == 'tableau') s -= m.index == 0 ? 20 : 2;
      if (to.label == 'cell') s -= 3;
      if (from.label == 'waste') s += 2;
      // Golf plays onto the waste; Pyramid pairs onto a card.
      if (to.label == 'waste' || to.label == 'pyramid') s += 5;
      // Moving a whole run between two columns gains nothing by itself.
      if (from.label == 'tableau' &&
          to.label == 'tableau' &&
          hiddenUnder(m) == 0 &&
          m.index! > 0) {
        final below = from.cards[m.index! - 1].card;
        final mover = from.cards[m.index!].card;
        final natural =
            below != null && mover != null && below.rank == mover.rank + 1;
        if (natural) s -= 15;
      }
      return s + rng.nextDouble();
    }

    final best = moves.reduce((a, b) => score(a) >= score(b) ? a : b);
    return score(best) <= 0 ? 'resign' : best.id;
  }
}
