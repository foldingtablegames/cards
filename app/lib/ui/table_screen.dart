import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_ui/ftg_ui.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import '../session/game_session.dart';
import 'appearance_screen.dart';
import 'guide_links.dart';
import 'peg_board.dart';
import 'solitaire_board.dart';
import 'suit_picker.dart';

/// The shared table every game is played on. It draws whatever the game's
/// [TableView] describes: seats, piles, your hand, and the moves you can
/// make, tied to cards and piles or shown as buttons.
class TableScreen extends StatefulWidget {
  final GameSession session;
  final String title;
  final bool ownsSession;

  /// The game being played, for the `?` button that opens its rules (#81).
  final GameInfo? game;

  const TableScreen({
    super.key,
    required this.session,
    required this.title,
    this.ownsSession = true,
    this.game,
  });

  @override
  State<TableScreen> createState() => _TableScreenState();
}

/// Your line under the buttons: name followed by each of the seat's detail
/// lines. Games leave individual detail lines empty (Bridge and Pinochle
/// before you have bid, Cribbage when you aren't the dealer), so empty lines
/// are dropped instead of leaving doubled or trailing separator dots (#45).
String seatLine(SeatView me) => [
  me.name,
  ...me.detail.split('\n').where((l) => l.trim().isNotEmpty),
].join(' · ');

class _TableScreenState extends State<TableScreen> {
  /// The table's sizes, kept for the whole game at one window size.
  final _metrics = _MetricsCache();

  @override
  void dispose() {
    if (widget.ownsSession) widget.session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) {
        final view = widget.session.view;
        final theme = GameTheme.of(context);
        final style = theme.style;
        return Scaffold(
          backgroundColor: style.background,
          appBar: AppBar(
            // A short window (a phone on its side) keeps more room for the
            // table under a slimmer bar.
            toolbarHeight: MediaQuery.sizeOf(context).height < 500 ? 44 : null,
            title: Text(widget.title),
            actions: [
              if (widget.game != null) GuideButton(game: widget.game!),
              IconButton(
                tooltip: 'Cards and table',
                icon: const Icon(Icons.palette_outlined),
                onPressed: () => openAppearance(context),
              ),
              if (view != null && view.scores.isNotEmpty)
                IconButton(
                  tooltip: 'Scores',
                  icon: const Icon(Icons.leaderboard_outlined),
                  onPressed: () => _showScores(context, view),
                ),
              // Games that let you give up (Gin Rummy) get a flag here,
              // behind a confirmation; Solitaire's board has its own.
              if (view != null &&
                  view.extra['solitaire'] != true &&
                  view.moves.any((m) => m.id == 'resign'))
                IconButton(
                  key: const ValueKey('resign'),
                  tooltip: 'Give up',
                  icon: const Icon(Icons.flag_outlined),
                  onPressed: () => _confirmResign(context),
                ),
              if (view != null)
                IconButton(
                  tooltip: 'Game log',
                  icon: const Icon(Icons.history),
                  onPressed: () => _showLog(context, view),
                ),
            ],
          ),
          body: DecoratedBox(
            decoration: style.decoration,
            child: Theme(
              data: theme.tableMaterialTheme(Theme.of(context)),
              child: view == null
                  ? Center(
                      child: Text(
                        widget.session.error ?? 'Dealing…',
                        style: TextStyle(color: style.text),
                      ),
                    )
                  : Stack(
                      children: [
                        if (view.extra['solitaire'] == true)
                          SolitaireBoard(
                            view: view,
                            onMove: widget.session.play,
                          )
                        else
                          _Table(
                            view: view,
                            onMove: widget.session.play,
                            metrics: _metrics,
                          ),
                        if (view.over) _gameOver(context, view, style),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _gameOver(BuildContext context, TableView view, TableStyle style) =>
      Align(
        alignment: Alignment.center,
        // Scrolls on short screens (a phone on its side) instead of
        // running off the bottom.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              elevation: 8,
              color: style.panel,
              textStyle: TextStyle(color: style.onPanel),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      view.status,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(color: style.onPanel),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    if (view.scores.isNotEmpty)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: _ScoreTable(rows: view.scores),
                      ),
                    for (final n in widget.session.resultNotes)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(n),
                      ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Leave table'),
                        ),
                        if (widget.session.canRematch)
                          FilledButton(
                            onPressed: widget.session.rematch,
                            child: const Text('Play again'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  void _showScores(BuildContext context, TableView view) => showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Scores'),
      content: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: _ScoreTable(rows: view.scores),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  Future<void> _confirmResign(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Give up this game?'),
        content: const Text('Your opponent wins the game.'),
        actions: [
          TextButton(
            key: const ValueKey('resign-cancel'),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep playing'),
          ),
          FilledButton(
            key: const ValueKey('resign-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Give up'),
          ),
        ],
      ),
    );
    if (ok == true) widget.session.play('resign');
  }

  void _showLog(BuildContext context, TableView view) =>
      showModalBottomSheet<void>(
        context: context,
        builder: (_) => ListView(
          padding: const EdgeInsets.all(16),
          reverse: true,
          children: [
            for (final l in view.log.reversed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(l),
              ),
          ],
        ),
      );
}

class _ScoreTable extends StatelessWidget {
  final List<List<String>> rows;
  const _ScoreTable({required this.rows});

  @override
  Widget build(BuildContext context) => Table(
    defaultColumnWidth: const IntrinsicColumnWidth(),
    children: [
      for (var r = 0; r < rows.length; r++)
        TableRow(
          children: [
            for (final c in rows[r])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  c,
                  style: TextStyle(fontWeight: r == 0 ? FontWeight.bold : null),
                ),
              ),
          ],
        ),
    ],
  );
}

/// Sizes the table uses for one game on one screen. They depend only on
/// the screen size, the system text size, the number of seats and the
/// game's fixed parts (seat piles, a peg board), never on game state, so
/// nothing moves around as chips, actions or piles change. Rotating the
/// device, resizing the window or changing the text size recomputes them.
///
/// [_Metrics.fit] picks the largest cards that let the whole table fit the
/// window, so your hand and the action buttons are always on screen without
/// scrolling. Short windows get a compact table: seats with the card back
/// beside the text, then a one-line status, or on a wide, short window (a
/// phone on its side) the status and buttons beside your hand.
///
/// Every line of text gets a box tall enough for its font at the current
/// text size, so labels are never cut off at the top or bottom.
/// Keeps a table's [_Metrics] while the window, the players, the text size
/// and the scoring board stay the same, so the table doesn't shift mid-game.
class _MetricsCache {
  Object? _key;
  _Metrics? _metrics;

  _Metrics get(Object key, _Metrics Function() fit) {
    if (_metrics == null || key != _key) {
      _key = key;
      _metrics = fit();
    }
    return _metrics!;
  }
}

class _Metrics {
  final double cardW;
  final double seatW;
  final double seatCardW;
  final int seatPileCards;

  /// Rows of opponents: seats wrap onto more rows on a narrow screen.
  final int seatRows;

  /// How much the system text size enlarges text (1 at the default size).
  final double text;

  /// Height of the scoring board in the middle of the table (Cribbage),
  /// or 0.
  final double boardH;

  /// Seats put the card back beside their text (and a wide seat its pile
  /// too), so they are shorter.
  final bool compact;

  /// The status, the buttons and your own line sit beside your hand
  /// instead of above it.
  final bool side;

  final double width;

  /// The table doesn't fit even at its smallest (very large text, or six
  /// players with piles in their seats on the smallest phones), so it
  /// scrolls rather than cutting anything off.
  final bool scrolls;

  /// The smallest cards the table uses: still easy to read and tap.
  static const minCardW = 36.0;
  static const minSeatCardW = 22.0;

  /// The largest your hand gets, on a roomy desktop window.
  static const maxCardW = 120.0;

  /// Your hand's full size: a fifth of the width, so a phone held upright
  /// still shows a 13-card hand without squeezing the corner indexes.
  static double fullCardW(double width) => (width / 5).clamp(56.0, maxCardW);

  /// The cards in the middle of the table may grow into the room left
  /// there, up to this much larger than your hand.
  static const middleGrowth = 1.4;

  /// The smallest the middle of the table's cards get to fit its room:
  /// three quarters of your hand's size. If they don't fit even then, they
  /// stay your hand's size and the middle scrolls.
  double get middleLeastCardW => min(cardW, max(minCardW, cardW * 0.75));

  _Metrics._(
    this.width,
    int opponents,
    this.seatPileCards,
    this.text,
    this.boardH, {
    required double scale,
    required this.compact,
    required this.side,
    required this.statusLines,
    this.ownBeside = false,
    this.scrolls = false,
  }) : seatRows = _rows(width, opponents),
       cardW = max(minCardW, fullCardW(width) * scale),
       seatW = _seatW(width, opponents),
       seatCardW = max(minSeatCardW, min(48.0, max(30.0, width / 22)) * scale);

  /// The roomiest table that fits [box]. Cards shrink before the table
  /// turns compact, but not below 70% of their full size; only if the
  /// compact table still doesn't fit do they shrink further.
  ///
  /// [middleFits] says whether the middle of the table's piles fit a room
  /// at a card width. The table first looks for a size at which they fit
  /// at three quarters of your hand's size, so a big middle (the Kings
  /// Corner layout, Rummy melds) takes room from your hand rather than
  /// scrolling; if no such size is roomy enough, the middle may scroll.
  static _Metrics fit(
    BoxConstraints box,
    int opponents,
    int seatPileCards,
    double text, {
    double boardH = 0,
    bool Function(_Metrics m, Size room, double cardW)? middleFits,
  }) {
    final w = box.maxWidth;
    final h = box.maxHeight;
    // Status and buttons beside the hand need room across for both.
    final wide = w >= 560 && w >= h * 1.25;
    final layouts = [
      (compact: false, side: false, lines: 2, own: false),
      (compact: true, side: false, lines: 2, own: false),
      (compact: true, side: false, lines: 2, own: true),
      if (wide)
        (compact: true, side: true, lines: 1, own: false)
      else
        (compact: true, side: false, lines: 1, own: true),
    ];
    _Metrics make(
      ({bool compact, bool side, int lines, bool own}) l,
      double scale,
    ) => _Metrics._(
      w,
      opponents,
      seatPileCards,
      text,
      boardH,
      scale: scale,
      compact: l.compact,
      side: l.side,
      statusLines: l.lines,
      ownBeside: l.own && seatPileCards > 0,
    );
    bool fits(_Metrics m, bool middle) =>
        m.fixedH + m.middleMinH <= h &&
        (!middle ||
            middleFits == null ||
            middleFits(m, Size(w, h - m.fixedH), m.middleLeastCardW));
    for (final (least, middle) in [
      (0.7, true),
      (0.7, false),
      (0.0, true),
      (0.0, false),
    ]) {
      for (final l in layouts) {
        if (!fits(make(l, least), middle)) continue;
        // Heights only grow with the cards, so halve the gap to the
        // largest scale that still fits.
        var lo = least, hi = 1.0;
        if (fits(make(l, hi), middle)) return make(l, hi);
        for (var i = 0; i < 14; i++) {
          final mid = (lo + hi) / 2;
          if (fits(make(l, mid), middle)) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        return make(l, lo);
      }
    }
    final l = layouts.last;
    return _Metrics._(
      w,
      opponents,
      seatPileCards,
      text,
      boardH,
      scale: 0,
      compact: l.compact,
      side: l.side,
      statusLines: l.lines,
      ownBeside: l.own && seatPileCards > 0,
      scrolls: true,
    );
  }

  static double _seatW(double width, int opponents) => opponents == 0
      ? 150
      : ((width - 16 - 8 * (opponents - 1)) / opponents).clamp(104.0, 170.0);

  /// How many rows the seats take: they sit 8 apart in the width left
  /// after 8 px of padding on each side.
  static int _rows(double width, int opponents) {
    if (opponents <= 1) return 1;
    final perRow = max(
      1,
      ((width - 8) / (_seatW(width, opponents) + 8) + 1e-6).floor(),
    );
    return (opponents / perRow).ceil();
  }

  /// A seat's name line (14 px bold).
  double get nameH => 20 * text;

  /// One line of 12 px seat or pile text.
  double get lineH => 16 * text;

  /// Lines of status text (16 px).
  final int statusLines;

  /// Your own pile sits beside the status and buttons instead of above
  /// them.
  final bool ownBeside;
  double get statusH => (statusLines == 1 ? 26 : 46) * text;

  /// Your own name and details under the buttons.
  double get meH => 21 * text;

  /// The row of action buttons, and each button in it.
  double get buttonH => max(40.0, 24 + 18 * text);
  double get buttonsH => buttonH + 8;

  /// The seat's card back: in a compact seat no taller than two lines of
  /// text, so it leaves the text room across.
  double get backW =>
      compact ? min(seatCardW * 0.7, 2 * lineH * cardAspect) : seatCardW * 0.7;
  double get backH => backW / cardAspect;

  /// Cards a seat has played or shown: halfway between the seat's small
  /// cards and the full-size cards in the middle of the table, so they are
  /// easy to read, but never wider than fits across the seat. Two shown
  /// cards sit side by side (Hold'em); more fan out (Cribbage, Go Fish).
  double get seatPileCardW {
    final room = pileRoomW;
    final n = seatPileCards;
    final fits = n <= 1
        ? room
        : n == 2
        ? (room - 4) / 2
        : room / (1 + 0.35 * (n - 1));
    return max(seatCardW, min((seatCardW + cardW) / 2, fits));
  }

  double get pileH =>
      seatPileCards == 0 ? 0 : seatPileCardW / cardAspect + lineH + 4;

  /// Lines of seat text beside the card back in a compact seat: two lines
  /// of detail and the last action. A narrow seat (a phone held upright)
  /// puts the last action after the name instead, to save a line.
  int get compactLines => pileBeside ? 3 : 2;

  /// The last action follows the name instead of having its own line.
  bool get actionByName => compact && !pileBeside;

  /// A compact seat wide enough for it keeps its pile beside its text
  /// instead of under it.
  bool get pileBeside => compact && seatPileCards > 0 && seatW >= 150;

  /// How wide a seat's pile may be.
  /// Beside the text it takes a little under half the seat, so chip counts
  /// and scores stay readable.
  double get pileRoomW => pileBeside ? (seatW - 16 - 6) * 0.42 : seatW - 16;

  /// A seat: its name, two lines of detail, the last action and its card
  /// back, stacked; or in a compact seat, the back beside the lines of
  /// text under the name. Its pile goes under all that, or beside it.
  double get seatH {
    final text =
        nameH +
        (compact
            ? max(compactLines * lineH, backH)
            : 2 * lineH + 4 + backH + 4 + lineH);
    if (pileBeside) return 16 + max(text, pileH);
    return 16 + text + (pileH > 0 ? 4 + pileH : 0);
  }

  double get handH => cardW / cardAspect + 14;

  /// The status, the buttons and your own line.
  double get controlsH => statusH + buttonsH + meH;

  /// How wide the status and buttons are when they sit beside the hand.
  double get sideW => min(520.0, width * 0.5);

  /// Everything but the middle of the table.
  double get fixedH =>
      seatRows * (seatH + 8) +
      8 +
      (side
          ? max(max(controlsH, handH), pileH)
          : ownBeside
          ? max(pileH, statusH + buttonsH) + meH + handH
          : pileH + controlsH + handH) +
      8;

  /// The least the middle of the table needs: one row of piles, under the
  /// scoring board if there is one.
  double get middleMinH {
    final piles = cardW / cardAspect + lineH + 8;
    if (boardH == 0) return piles;
    // Beside the hand there is room across for the piles beside the board.
    return side ? max(piles, boardH + 8) : piles + boardH + 12;
  }

  /// How wide the scoring board is: narrower beside the piles.
  double get boardW => side ? min(420.0, width * 0.45) : min(width - 24, 560.0);
}

/// A line of text that shrinks to fit its box instead of being cut off.
/// The line height is fixed, so a suit symbol (drawn from another font)
/// doesn't make the line taller than the box.
Widget _fitLine(String text, TextStyle style, {TextAlign? align}) => FittedBox(
  fit: BoxFit.scaleDown,
  child: Text(
    text,
    maxLines: 1,
    textAlign: align,
    style: style,
    strutStyle: StrutStyle(
      fontSize: style.fontSize,
      height: 1.2,
      forceStrutHeight: true,
    ),
  ),
);

class _Table extends StatelessWidget {
  final TableView view;
  final void Function(String) onMove;
  final _MetricsCache metrics;

  const _Table({
    required this.view,
    required this.onMove,
    required this.metrics,
  });

  List<MoveOption> _movesForCard(Card c) => [
    for (final m in view.moves)
      if (m.card == c.code) m,
  ];

  List<MoveOption> _movesForPile(String pile, int? index) => [
    for (final m in view.moves)
      if (m.pile == pile && (m.index == null || m.index == index)) m,
  ];

  Future<void> _choose(BuildContext context, List<MoveOption> moves) async {
    if (moves.isEmpty) return;
    final entries = _MoveEntry.collect(moves);
    if (entries.length == 1) return _run(context, entries.single);
    final picked = await showModalBottomSheet<_MoveEntry>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final e in entries)
              ListTile(
                title: Text(e.label),
                onTap: () => Navigator.pop(ctx, e),
              ),
          ],
        ),
      ),
    );
    if (picked != null && context.mounted) await _run(context, picked);
  }

  /// Makes a plain move, or opens the suit picker for a suit choice.
  Future<void> _run(BuildContext context, _MoveEntry e) async {
    if (e.suitChoice == null) return onMove(e.moves.single.id);
    final id = await showSuitPicker(context, e.suitChoice!);
    if (id != null) onMove(id);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final others = [
          for (final s in view.seats)
            if (s.seat != view.you) s,
        ];
        final board = view.extra['pegBoard'] is Map
            ? (view.extra['pegBoard'] as Map).cast<String, Object?>()
            : null;
        final shared = [
          for (final p in view.piles)
            if (p.owner == null) p,
        ];
        final text = MediaQuery.textScalerOf(context).scale(14) / 14;
        final boardH = board == null ? 0.0 : PegBoard.heightFor(board);
        // Sized once per window size: a pile that turns up mid-game (a
        // ninth Canasta meld) scrolls in the middle rather than shrinking
        // your hand and moving everything below it.
        final m = metrics.get(
          (box, others.length, view.seatPileCards, text, boardH),
          () => _Metrics.fit(
            box,
            others.length,
            view.seatPileCards,
            text,
            boardH: boardH,
            // Only piles that keep their size through a game count, so the
            // table never shifts when one appears (Gin Rummy's melds at the
            // end of a hand); those piles size to the room left.
            middleFits: (m, room, w) => middleFits(
              [
                for (final p in shared)
                  if (p.layout == PileLayout.stack || p.capacity != null) p,
              ],
              board == null ? null : Size(m.boardW, m.boardH),
              m.lineH,
              room,
              w,
            ),
          ),
        );
        // Only if the table can't fit even at its smallest does it scroll,
        // instead of being cut off (see _Metrics.scrolls).
        final scrolls = m.scrolls;
        final style = GameTheme.of(context).style;
        final me = view.you >= 0 ? view.seats[view.you] : null;
        // Buttons sized to the row they sit in: the table theme's roomy
        // padding would make them taller than the row and cut off labels.
        final buttonStyle = ButtonStyle(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 16),
          ),
          minimumSize: WidgetStatePropertyAll(Size(56, m.buttonH)),
          fixedSize: WidgetStatePropertyAll(Size.fromHeight(m.buttonH)),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.standard,
        );
        final buttons = _MoveEntry.collect([
          for (final mv in view.moves)
            if (mv.card == null && mv.pile == null && mv.id != 'resign') mv,
        ]);
        PileView? ownPile(int seat) =>
            view.piles.where((p) => p.owner == seat).firstOrNull;
        Widget middleAt(double w) => Center(
          child: SingleChildScrollView(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: _middleSpacing,
              runSpacing: _middleRunSpacing,
              children: [
                // Games with a scoring board (Cribbage) show it first.
                if (board != null) PegBoard(data: board, width: m.boardW),
                for (final p in shared) _pile(context, p, m, w),
              ],
            ),
          ),
        );
        // The middle of the table's cards grow into the room it has, so
        // the stock, discard and played cards are as large as fits.
        final middle = scrolls
            ? middleAt(m.cardW)
            : LayoutBuilder(
                builder: (context, mid) => middleAt(
                  middleCardW(
                    shared,
                    m,
                    Size(mid.maxWidth, mid.maxHeight),
                    board == null ? null : Size(m.boardW, m.boardH),
                  ),
                ),
              );
        // Your own pile (the card you played): above the status, or beside
        // your hand when the status and buttons sit there too.
        final ownPiles = me != null && m.seatPileCards > 0
            ? SizedBox(
                key: const ValueKey('ownPiles'),
                width: m.ownBeside || m.side ? m.pileRoomW + 16 : m.seatW,
                height: m.pileH,
                child: Center(child: _seatPile(context, ownPile(view.you), m)),
              )
            : null;
        final controls = <Widget>[
          // Status: always one or two lines tall (see _Metrics).
          SizedBox(
            key: const ValueKey('status'),
            height: m.statusH,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: Text(
                  view.status,
                  textAlign: TextAlign.center,
                  maxLines: m.statusLines,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: style.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  // Suits come from another font with taller lines; a
                  // fixed line height keeps two lines inside the box.
                  strutStyle: const StrutStyle(
                    fontSize: 16,
                    height: 1.25,
                    forceStrutHeight: true,
                  ),
                ),
              ),
            ),
          ),
          // Action buttons: room is kept even when there are none, and
          // extra buttons scroll sideways instead of wrapping.
          SizedBox(
            key: const ValueKey('buttons'),
            height: m.buttonsH,
            child: _ButtonRow(
              barColor: style.textMuted,
              children: [
                for (final e in buttons)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: e.moves.first.group == null
                        ? FilledButton(
                            style: buttonStyle,
                            onPressed: () => _run(context, e),
                            child: Text(e.label),
                          )
                        : FilledButton.tonal(
                            style: buttonStyle,
                            onPressed: () => _run(context, e),
                            child: Text(e.label),
                          ),
                  ),
              ],
            ),
          ),
        ];
        final meLine = <Widget>[
          SizedBox(
            height: m.meH,
            child: me == null
                ? null
                : Text(
                    seatLine(me),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: style.textMuted),
                  ),
          ),
        ];
        final table = Column(
          children: [
            // Opponents: fixed-size seats in a stable order.
            Padding(
              padding: const EdgeInsets.all(8),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in others)
                    _SeatBox(
                      key: ValueKey('seat${s.seat}'),
                      seat: s,
                      partner: s.team != null && s.team == me?.team,
                      m: m,
                      pile: m.seatPileCards > 0
                          ? _seatPile(context, ownPile(s.seat), m)
                          : null,
                    ),
                ],
              ),
            ),
            // Middle of the table: piles keep their reserved size.
            if (scrolls)
              Padding(padding: const EdgeInsets.all(8), child: middle)
            else
              Expanded(child: middle),
            if (!m.side && !m.ownBeside) ?ownPiles,
            if (m.side)
              SizedBox(
                height: max(max(m.handH, m.controlsH), m.pileH),
                child: Row(
                  children: [
                    ?ownPiles,
                    Expanded(
                      child: Center(
                        child: _hand(
                          context,
                          box.maxWidth -
                              m.sideW -
                              (ownPiles == null ? 0 : m.pileRoomW + 16),
                          m,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: m.sideW,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [...controls, ...meLine],
                      ),
                    ),
                  ],
                ),
              )
            else if (m.ownBeside && ownPiles != null)
              // A short window: your pile sits beside the status and buttons.
              SizedBox(
                height: max(m.pileH, m.statusH + m.buttonsH),
                child: Row(
                  children: [
                    ownPiles,
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: controls,
                      ),
                    ),
                  ],
                ),
              ),
            if (!m.side) ...[
              if (!(m.ownBeside && ownPiles != null)) ...controls,
              ...meLine,
              _hand(context, box.maxWidth, m),
            ],
            const SizedBox(height: 8),
          ],
        );
        if (!scrolls) return table;
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: table,
          ),
        );
      },
    );
  }

  Widget _hand(BuildContext context, double maxWidth, _Metrics m) {
    final hand = view.hand;
    if (hand.isEmpty) return SizedBox(height: m.handH);
    final avail = maxWidth - 24;
    // A long hand (Canasta, a big Go Fish draw) takes smaller cards rather
    // than covering their corners: each card shows at least 30% of itself.
    final cardW = max(
      _Metrics.minCardW,
      min(m.cardW, avail / (1 + 0.3 * (hand.length - 1))),
    );
    // Smaller cards sit at the bottom of the room kept for the hand.
    final drop = (m.cardW - cardW) / cardAspect;
    final step = hand.length == 1
        ? cardW
        : min(cardW * 0.62, (avail - cardW) / (hand.length - 1));
    return SizedBox(
      key: const ValueKey('hand'),
      height: m.handH,
      width: step * (hand.length - 1) + cardW,
      child: Stack(
        children: [
          for (var i = 0; i < hand.length; i++)
            Builder(
              builder: (context) {
                final moves = _movesForCard(hand[i]);
                final can = moves.isNotEmpty;
                return Positioned(
                  left: i * step,
                  top: drop + (can ? 0 : 14),
                  child: GestureDetector(
                    onTap: can ? () => _choose(context, moves) : null,
                    child: MouseRegion(
                      cursor: can
                          ? SystemMouseCursors.click
                          : MouseCursor.defer,
                      child: PlayingCardView(
                        card: hand[i],
                        width: cardW,
                        selectable: can,
                        dimmed: view.yourTurn && !can,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  /// Width a pile always takes, from its capacity (or its cards).
  static double pileWidth(PileView p, double w) {
    // A pile with a capacity keeps that width and squeezes its cards if
    // more arrive, so the table never shifts.
    final n = max(
      1,
      p.capacity ?? (p.layout == PileLayout.stack ? 1 : p.cards.length),
    );
    return switch (p.layout) {
      PileLayout.stack => w,
      PileLayout.fan => w + w * 0.35 * (n - 1),
      PileLayout.row => (w + 4) * n - 4,
    };
  }

  Widget _cards(BuildContext context, PileView p, double w, double width) {
    final whole = _movesForPile(
      p.id,
      null,
    ).where((m) => m.index == null).toList();
    if (p.layout == PileLayout.stack) {
      return p.cards.isEmpty
          ? EmptySlot(width: w)
          : slotView(p.cards.last, w, selectable: whole.isNotEmpty);
    }
    final n = p.cards.length;
    final natural = p.layout == PileLayout.fan ? w * 0.35 : w + 4;
    final step = n <= 1 ? 0.0 : min(natural, (width - w) / (n - 1));
    final cap = p.capacity ?? 0;
    return SizedBox(
      width: width,
      height: w / cardAspect,
      child: Stack(
        children: [
          // Faint outlines where the rest of a row will go (the board).
          if (p.layout == PileLayout.row)
            for (var i = n; i < cap; i++)
              Positioned(
                left: i * natural,
                child: EmptySlot(width: w),
              ),
          // An unlabelled empty fan is a reserved spot (an unused meld
          // slot): it keeps its space but draws nothing.
          if (n == 0 && p.layout == PileLayout.fan && p.label.isNotEmpty)
            EmptySlot(width: w),
          for (var i = 0; i < n; i++)
            Positioned(
              left: i * step,
              child: Builder(
                builder: (context) {
                  final ms = _movesForPile(
                    p.id,
                    i,
                  ).where((m) => m.index == i).toList();
                  return GestureDetector(
                    onTap: ms.isEmpty ? null : () => _choose(context, ms),
                    child: slotView(p.cards[i], w, selectable: ms.isNotEmpty),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  static const _middleSpacing = 16.0;
  static const _middleRunSpacing = 12.0;

  /// How wide a shared pile is, cards and label, at card width [w].
  static double pileBoxW(PileView p, double w) => max(pileWidth(p, w), w * 1.6);

  /// Whether the middle of the table's [piles] (after the scoring [board],
  /// if any) fit [room] at card width [w], wrapping onto rows the way the
  /// middle's [Wrap] lays them out.
  static bool middleFits(
    List<PileView> piles,
    Size? board,
    double lineH,
    Size room,
    double w,
  ) {
    if (!room.width.isFinite || !room.height.isFinite) return true;
    final across = room.width - 16;
    final items = [
      ?board,
      for (final p in piles) Size(pileBoxW(p, w), w / cardAspect + 2 + lineH),
    ];
    var height = 0.0, runW = 0.0, runH = 0.0;
    var first = true;
    for (final it in items) {
      if (it.width > across + 0.5) return false;
      if (!first && runW + _middleSpacing + it.width > across + 0.5) {
        height += runH + _middleRunSpacing;
        runW = it.width;
        runH = it.height;
      } else {
        runW += (first ? 0 : _middleSpacing) + it.width;
        runH = max(runH, it.height);
      }
      first = false;
    }
    return height + runH <= room.height - 4;
  }

  /// The largest card width at which the middle of the table's piles fit
  /// [room] without scrolling, from [_Metrics.middleLeastCardW] up to
  /// [_Metrics.middleGrowth] times your hand's size.
  static double middleCardW(
    List<PileView> piles,
    _Metrics m,
    Size room,
    Size? board,
  ) {
    if (piles.isEmpty) return m.cardW;
    bool fits(double w) => middleFits(piles, board, m.lineH, room, w);
    final most = m.cardW * _Metrics.middleGrowth;
    if (fits(most)) return most;
    var hi = most;
    var lo = m.middleLeastCardW;
    if (!fits(lo)) {
      // Piles that only show for a moment (Gin Rummy's melds at the end of
      // a hand) may shrink further, to the old phone size, to stay in view.
      // If even that isn't enough (Rummy melds on a phone), the cards keep
      // your hand's size and the middle scrolls.
      const smallest = 44.0;
      if (lo <= smallest || !fits(smallest)) return m.cardW;
      hi = lo;
      lo = smallest;
    }
    for (var i = 0; i < 14; i++) {
      final mid = (lo + hi) / 2;
      if (fits(mid)) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  Widget _pile(BuildContext context, PileView p, _Metrics m, double w) {
    final whole = _movesForPile(
      p.id,
      null,
    ).where((m) => m.index == null).toList();
    final width = pileBoxW(p, w);
    return GestureDetector(
      key: ValueKey('pile-${p.id}'),
      onTap: whole.isEmpty ? null : () => _choose(context, whole),
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _cards(context, p, w, pileWidth(p, w)),
            const SizedBox(height: 2),
            SizedBox(
              height: m.lineH,
              child: _fitLine(
                p.layout == PileLayout.stack && p.count > 1
                    ? '${p.label} (${p.count})'
                    : p.label,
                TextStyle(
                  color: GameTheme.of(context).style.textMuted,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A seat's own pile, shrunk to fit the room every seat keeps for it.
  Widget _seatPile(BuildContext context, PileView? p, _Metrics m) {
    final boxW = m.pileRoomW;
    final cardH = m.seatPileCardW / cardAspect;
    return SizedBox(
      width: boxW,
      height: m.pileH,
      child: p == null
          ? null
          : Column(
              children: [
                SizedBox(
                  width: boxW,
                  height: cardH,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _cards(
                      context,
                      p,
                      m.seatPileCardW,
                      max(pileWidth(p, m.seatPileCardW), m.seatPileCardW),
                    ),
                  ),
                ),
                SizedBox(
                  height: m.lineH + 4,
                  child: _fitLine(
                    p.label,
                    TextStyle(
                      color: GameTheme.of(context).style.textFaint,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// The row of action buttons. When there are more than fit (a Spades bid
/// from Nil to 13), the row scrolls sideways: a bar under the buttons shows
/// that there are more, and the row scrolls by touch, trackpad, mouse drag
/// or mouse wheel, so no button is out of reach on a phone or a computer.
class _ButtonRow extends StatefulWidget {
  final List<Widget> children;
  final Color barColor;

  const _ButtonRow({required this.children, required this.barColor});

  @override
  State<_ButtonRow> createState() => _ButtonRowState();
}

class _ButtonRowState extends State<_ButtonRow> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// A mouse wheel scrolls up and down; turn that into sideways movement.
  void _wheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_scroll.hasClients) return;
    final pos = _scroll.position;
    final delta = event.scrollDelta.dx != 0
        ? event.scrollDelta.dx
        : event.scrollDelta.dy;
    if (delta == 0 || pos.maxScrollExtent <= 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      _scroll.jumpTo(
        (pos.pixels + delta).clamp(pos.minScrollExtent, pos.maxScrollExtent),
      );
    });
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Listener(
      onPointerSignal: _wheel,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: PointerDeviceKind.values.toSet(),
          scrollbars: false,
        ),
        // The bar sits in the spare room under the buttons, and only shows
        // when the row is wider than the screen.
        child: RawScrollbar(
          controller: _scroll,
          thumbVisibility: true,
          thickness: 3,
          radius: const Radius.circular(2),
          crossAxisMargin: 1,
          mainAxisMargin: 8,
          thumbColor: widget.barColor.withValues(alpha: 0.6),
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
            child: Row(children: widget.children),
          ),
        ),
      ),
    ),
  );
}

/// One opponent. Every part has a fixed height and text is clipped to fit,
/// so the box never changes size during a game.
class _SeatBox extends StatelessWidget {
  final SeatView seat;
  final _Metrics m;
  final Widget? pile;

  final bool partner;

  const _SeatBox({
    super.key,
    required this.seat,
    required this.m,
    this.pile,
    this.partner = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = GameTheme.of(context);
    final ts = theme.style;
    // Each line keeps its height and shrinks sideways to fit the seat, so
    // nothing (a score, a bag count) is cut off with an ellipsis.
    Widget line(String text, TextStyle style) => SizedBox(
      height: m.lineH,
      width: double.infinity,
      child: _fitLine(text, style, align: TextAlign.center),
    );
    // The detail has two lines; anything past the second joins it.
    final detail = seat.detail.split('\n');
    final detailLines = [
      detail.first,
      detail.length > 1 ? detail.skip(1).join(' · ') : '',
    ];
    final lines = [
      for (final l in detailLines)
        line(l, TextStyle(color: ts.textMuted, fontSize: 12)),
      line(seat.lastAction ?? '', TextStyle(color: ts.textFaint, fontSize: 12)),
    ];
    final back = SizedBox(
      height: m.backH,
      child: seat.handCount > 0
          ? CardBackView(width: m.backW, label: '${seat.handCount}')
          // No cards: a blank outline holds the same space.
          : EmptySlot(width: m.backW),
    );
    // A short window: the card back sits beside the lines of text.
    final compactLines = SizedBox(
      height: max(m.compactLines * m.lineH, m.backH),
      child: Row(
        children: [
          back,
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: lines.take(m.compactLines).toList(),
            ),
          ),
        ],
      ),
    );
    // Only the colours animate: a seat's size follows the table at once,
    // so its contents never spill out while it would catch up.
    return SizedBox(
      width: m.seatW,
      height: m.seatH,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: seat.toAct ? ts.seatActive : ts.seat,
          border: Border.all(
            color: seat.toAct ? ts.seatActiveBorder : Colors.transparent,
            width: 2,
          ),
        ),
        child: m.pileBeside
            // A wide, short window: the pile sits beside the seat's text.
            ? Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [_nameLine(context, theme), compactLines],
                    ),
                  ),
                  const SizedBox(width: 6),
                  ?pile,
                ],
              )
            : Column(
                children: [
                  _nameLine(context, theme),
                  if (m.compact)
                    compactLines
                  else ...[
                    lines[0],
                    lines[1],
                    const SizedBox(height: 4),
                    back,
                    const SizedBox(height: 4),
                    lines[2],
                  ],
                  if (m.pileH > 0) ...[const SizedBox(height: 4), ?pile],
                ],
              ),
      ),
    );
  }

  /// The name, with the avatar beside it. The avatar fits in the name's
  /// own line, so seats are the same size with or without avatars.
  Widget _nameLine(BuildContext context, GameThemeData theme) {
    // Shrinks to fit rather than losing "(partner)" or a dealer mark. A
    // narrow compact seat has no line of its own for the last action: it
    // follows the name, in the faint seat colour, and shrinks with it.
    final action = m.actionByName && (seat.lastAction ?? '').isNotEmpty
        ? seat.lastAction
        : null;
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(
        TextSpan(
          text: partner ? '${seat.name} (partner)' : seat.name,
          children: [
            if (action != null)
              TextSpan(
                text: ' · $action',
                style: TextStyle(
                  color: theme.style.textFaint,
                  fontSize: 12,
                  fontWeight: FontWeight.normal,
                ),
              ),
          ],
        ),
        maxLines: 1,
        style: TextStyle(color: theme.style.text, fontWeight: FontWeight.bold),
      ),
    );
    return SizedBox(
      height: m.nameH,
      width: double.infinity,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (theme.avatars.visible) ...[
            theme.avatars.build(
              context,
              player: seat.name,
              seat: seat.seat,
              size: m.nameH - 2,
            ),
            const SizedBox(width: 6),
          ],
          Flexible(child: text),
        ],
      ),
    );
  }
}

/// One thing to offer the player: a single move, or every move of one suit
/// choice (which opens the suit picker).
class _MoveEntry {
  final List<MoveOption> moves;

  const _MoveEntry(this.moves);

  List<MoveOption>? get suitChoice => moves.first.picksSuit ? moves : null;

  String get label =>
      suitChoice == null ? moves.single.label : '${moves.first.choice}…';

  /// Folds moves that share a suit choice into one entry, kept where the
  /// first of them was.
  static List<_MoveEntry> collect(List<MoveOption> moves) {
    final out = <_MoveEntry>[];
    final byChoice = <String, List<MoveOption>>{};
    for (final m in moves) {
      if (!m.picksSuit) {
        out.add(_MoveEntry([m]));
      } else if (byChoice[m.choice!] case final list?) {
        list.add(m);
      } else {
        final list = byChoice[m.choice!] = [m];
        out.add(_MoveEntry(list));
      }
    }
    return out;
  }
}
