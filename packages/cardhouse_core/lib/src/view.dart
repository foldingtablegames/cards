import 'cards.dart';

/// A card as one player sees it: face up ([card] set) or face down.
class CardSlot {
  final Card? card;
  const CardSlot(this.card);
  const CardSlot.hidden() : card = null;

  bool get faceUp => card != null;

  Object? toJson() => card?.code;
  static CardSlot fromJson(Object? j) =>
      CardSlot(j == null ? null : Card.parse(j as String));
}

/// How a pile is laid out on the table.
enum PileLayout {
  /// Only the top card shows (stock, discard pile).
  stack,

  /// Cards overlap so every card is visible (melds, tricks, books).
  fan,

  /// Cards are spread out with no overlap (community cards, a hand to pick from).
  row,
}

/// A group of cards on the table: the stock, a discard pile, the current
/// trick, a player's books, the board in Hold'em.
class PileView {
  final String id;
  final String label;

  /// Visible cards, bottom first. May be fewer than [count] for a stack.
  final List<CardSlot> cards;
  final int count;
  final PileLayout layout;

  /// Seat this pile belongs to (shown near that seat), or null for the
  /// middle of the table.
  final int? owner;

  /// Most cards this pile will show at once (5 for a Hold'em board). The
  /// table reserves room for that many so the layout doesn't shift as cards
  /// arrive. Null means just the cards present.
  final int? capacity;

  const PileView({
    required this.id,
    required this.label,
    this.cards = const [],
    int? count,
    this.layout = PileLayout.stack,
    this.owner,
    this.capacity,
  }) : count = count ?? cards.length;

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'cards': [for (final c in cards) c.toJson()],
    'count': count,
    'layout': layout.name,
    if (owner != null) 'owner': owner,
    if (capacity != null) 'capacity': capacity,
  };

  factory PileView.fromJson(Map<String, Object?> j) => PileView(
    id: j['id'] as String,
    label: j['label'] as String,
    cards: [for (final c in j['cards'] as List) CardSlot.fromJson(c)],
    count: j['count'] as int,
    layout: PileLayout.values.byName(j['layout'] as String),
    owner: j['owner'] as int?,
    capacity: j['capacity'] as int?,
  );
}

/// One seat at the table as everyone sees it.
class SeatView {
  final int seat;
  final String name;
  final int handCount;

  /// Short line under the name: "12 pts", "Bid 4", "1,240 chips".
  final String detail;
  final bool toAct;
  final int? team;

  /// The last thing this seat did, shown briefly ("Asked for 7s").
  final String? lastAction;

  const SeatView({
    required this.seat,
    required this.name,
    required this.handCount,
    this.detail = '',
    this.toAct = false,
    this.team,
    this.lastAction,
  });

  Map<String, Object?> toJson() => {
    'seat': seat,
    'name': name,
    'handCount': handCount,
    'detail': detail,
    'toAct': toAct,
    if (team != null) 'team': team,
    if (lastAction != null) 'lastAction': lastAction,
  };

  factory SeatView.fromJson(Map<String, Object?> j) => SeatView(
    seat: j['seat'] as int,
    name: j['name'] as String,
    handCount: j['handCount'] as int,
    detail: j['detail'] as String? ?? '',
    toAct: j['toAct'] as bool? ?? false,
    team: j['team'] as int?,
    lastAction: j['lastAction'] as String?,
  );
}

/// Something a player can do right now.
///
/// A move is tied to the UI through [card] (tap that card in your hand),
/// or [pile] and optionally [index] (tap that pile, or that card in it).
/// Moves with neither are shown as buttons. When several moves share a card,
/// the player picks between them by [label].
class MoveOption {
  final String id;
  final String label;
  final String? card;
  final String? pile;
  final int? index;

  /// Moves with the same group are shown together (e.g. raise sizes).
  final String? group;

  /// Where the card goes, for games where you move cards between piles
  /// (Solitaire): drop the card from [pile]/[index] onto this pile.
  final String? target;

  /// For moves that name a suit (call trump, a wild eight, a bid's
  /// strain): the suit letter `C`, `D`, `H` or `S`, or `N` for no trump.
  /// The app shows moves that share a [choice] as one suit picker instead
  /// of a button or list entry each.
  final String? suit;

  /// Heading of the suit picker this move belongs to, like "Call trump".
  /// Moves with the same [choice] are offered together; when they are not
  /// tied to a card or pile, they share one button with this label.
  final String? choice;

  /// One line under the suit picker telling the player what to do.
  final String? hint;

  const MoveOption(
    this.id,
    this.label, {
    this.card,
    this.pile,
    this.index,
    this.group,
    this.target,
    this.suit,
    this.choice,
    this.hint,
  });

  /// True if this move belongs to a suit picker.
  bool get picksSuit => suit != null && choice != null;

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    if (card != null) 'card': card,
    if (pile != null) 'pile': pile,
    if (index != null) 'index': index,
    if (group != null) 'group': group,
    if (target != null) 'target': target,
    if (suit != null) 'suit': suit,
    if (choice != null) 'choice': choice,
    if (hint != null) 'hint': hint,
  };

  factory MoveOption.fromJson(Map<String, Object?> j) => MoveOption(
    j['id'] as String,
    j['label'] as String,
    card: j['card'] as String?,
    pile: j['pile'] as String?,
    index: j['index'] as int?,
    group: j['group'] as String?,
    target: j['target'] as String?,
    suit: j['suit'] as String?,
    choice: j['choice'] as String?,
    hint: j['hint'] as String?,
  );

  @override
  String toString() => id;
}

/// Everything one player is allowed to see, plus what they can do.
///
/// Views are plain data so the same object drives the local UI, is sent by
/// the room server as JSON, and is all a computer player gets to look at.
class TableView {
  final String gameId;

  /// The seat this view is for (-1 for a spectator).
  final int you;
  final List<SeatView> seats;
  final List<Card> hand;
  final List<PileView> piles;
  final List<MoveOption> moves;

  /// One line telling the player what is going on.
  final String status;

  /// Recent events, newest last.
  final List<String> log;

  /// Score table: a header row then one row per player or team.
  final List<List<String>> scores;
  final bool over;

  /// Game-specific extras for bots and custom widgets (Hold'em pot, etc.).
  final Map<String, Object?> extra;

  /// How many cards a seat's own piles (tricks, books, shown cards) may need.
  /// The table keeps that much room by every seat for the whole game, so
  /// seats don't change size when piles come and go. 0 if seats never
  /// have piles.
  final int seatPileCards;

  const TableView({
    required this.gameId,
    required this.you,
    required this.seats,
    this.hand = const [],
    this.piles = const [],
    this.moves = const [],
    this.status = '',
    this.log = const [],
    this.scores = const [],
    this.over = false,
    this.extra = const {},
    this.seatPileCards = 0,
  });

  bool get yourTurn => moves.isNotEmpty;

  PileView? pile(String id) {
    for (final p in piles) {
      if (p.id == id) return p;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'gameId': gameId,
    'you': you,
    'seats': [for (final s in seats) s.toJson()],
    'hand': [for (final c in hand) c.code],
    'piles': [for (final p in piles) p.toJson()],
    'moves': [for (final m in moves) m.toJson()],
    'status': status,
    'log': log,
    'scores': scores,
    'over': over,
    'extra': extra,
    'seatPileCards': seatPileCards,
  };

  factory TableView.fromJson(Map<String, Object?> j) => TableView(
    gameId: j['gameId'] as String,
    you: j['you'] as int,
    seats: [for (final s in j['seats'] as List) SeatView.fromJson(_map(s))],
    hand: [for (final c in j['hand'] as List) Card.parse(c as String)],
    piles: [for (final p in j['piles'] as List) PileView.fromJson(_map(p))],
    moves: [for (final m in j['moves'] as List) MoveOption.fromJson(_map(m))],
    status: j['status'] as String? ?? '',
    log: [for (final l in j['log'] as List? ?? const []) l as String],
    scores: [
      for (final r in j['scores'] as List? ?? const [])
        [for (final c in r as List) c as String],
    ],
    over: j['over'] as bool? ?? false,
    extra: _map(j['extra'] ?? const <String, Object?>{}),
    seatPileCards: j['seatPileCards'] as int? ?? 0,
  );
}

Map<String, Object?> _map(Object? o) => (o as Map).cast<String, Object?>();
