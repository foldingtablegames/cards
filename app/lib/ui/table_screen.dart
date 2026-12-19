import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_ui/ftg_ui.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import '../session/game_session.dart';
import 'appearance_screen.dart';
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

  const TableScreen({
    super.key,
    required this.session,
    required this.title,
    this.ownsSession = true,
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
            title: Text(widget.title),
            actions: [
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
                          _Table(view: view, onMove: widget.session.play),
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
/// the screen size, the system text size and the number of seats, never on
/// game state, so nothing moves around as chips, actions or piles change.
/// Rotating the device, resizing the window or changing the text size
/// recomputes them.
///
/// Every line of text gets a box tall enough for its font at the current
/// text size, so labels are never cut off at the top or bottom.
class _Metrics {
  final double cardW;
  final double seatW;
  final double seatCardW;
  final int seatPileCards;

  /// Rows of opponents: seats wrap onto more rows on a narrow screen.
  final int seatRows;

  /// How much the system text size enlarges text (1 at the default size).
  final double text;

  _Metrics(BoxConstraints box, int opponents, this.seatPileCards, this.text)
    : seatRows = _rows(box.maxWidth, opponents),
      cardW = min(
        min(90.0, max(44.0, box.maxWidth / 11)),
        // Short screens (a phone on its side) get smaller cards so the
        // hand still fits under the seats.
        max(40.0, box.maxHeight * 0.15),
      ),
      seatW = _seatW(box.maxWidth, opponents),
      seatCardW = min(
        min(48.0, max(30.0, box.maxWidth / 22)),
        max(26.0, box.maxHeight * 0.1),
      );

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

  /// The two-line status (16 px).
  double get statusH => 46 * text;

  /// Your own name and details under the buttons.
  double get meH => 21 * text;

  /// The row of action buttons, and each button in it.
  double get buttonH => max(40.0, 24 + 18 * text);
  double get buttonsH => buttonH + 8;

  double get backW => seatCardW * 0.7;
  double get backH => backW / cardAspect;

  /// Cards a seat has played or shown: halfway between the seat's small
  /// cards and the full-size cards in the middle of the table, so they are
  /// easy to read, but never wider than fits across the seat. Two shown
  /// cards sit side by side (Hold'em); more fan out (Cribbage, Go Fish).
  double get seatPileCardW {
    final room = seatW - 16;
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
  double get seatH =>
      16 +
      nameH +
      2 * lineH +
      4 +
      backH +
      4 +
      lineH +
      (pileH > 0 ? 4 + pileH : 0);
  double get handH => cardW / cardAspect + 14;

  /// Everything but the middle of the table.
  double get fixedH =>
      seatRows * (seatH + 8) + 8 + statusH + buttonsH + meH + handH + 8 + pileH;

  /// The least the middle of the table needs: one row of piles.
  double get middleMinH => cardW / cardAspect + lineH + 8;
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

  const _Table({required this.view, required this.onMove});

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
        final m = _Metrics(
          box,
          others.length,
          view.seatPileCards,
          MediaQuery.textScalerOf(context).scale(14) / 14,
        );
        // On a short screen (a phone on its side, or very large text) the
        // table can't all fit: it scrolls instead of being cut off.
        final scrolls = m.fixedH + m.middleMinH > box.maxHeight;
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
        final middle = Center(
          child: SingleChildScrollView(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                // Games with a scoring board (Cribbage) show it first.
                if (view.extra['pegBoard'] is Map)
                  PegBoard(
                    data: (view.extra['pegBoard'] as Map)
                        .cast<String, Object?>(),
                    width: min(box.maxWidth - 24, 560),
                  ),
                for (final p in view.piles)
                  if (p.owner == null) _pile(context, p, m),
              ],
            ),
          ),
        );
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
            if (me != null && m.seatPileCards > 0)
              SizedBox(
                key: const ValueKey('ownPiles'),
                width: m.seatW,
                height: m.pileH,
                child: _seatPile(context, ownPile(view.you), m),
              ),
            // Status: always two lines tall.
            SizedBox(
              key: const ValueKey('status'),
              height: m.statusH,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  child: Text(
                    view.status,
                    textAlign: TextAlign.center,
                    maxLines: 2,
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
            _hand(context, box.maxWidth, m),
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
    final cardW = m.cardW;
    if (hand.isEmpty) return SizedBox(height: m.handH);
    final avail = maxWidth - 24;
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
                  top: can ? 0 : 14,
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

  Widget _pile(BuildContext context, PileView p, _Metrics m) {
    final w = m.cardW;
    final whole = _movesForPile(
      p.id,
      null,
    ).where((m) => m.index == null).toList();
    final width = max(pileWidth(p, w), w * 1.6);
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
    final boxW = m.seatW - 16;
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
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: m.seatW,
      height: m.seatH,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: seat.toAct ? ts.seatActive : ts.seat,
        border: Border.all(
          color: seat.toAct ? ts.seatActiveBorder : Colors.transparent,
          width: 2,
        ),
      ),
      child: Column(
        children: [
          _nameLine(context, theme),
          for (final l in detailLines)
            line(l, TextStyle(color: ts.textMuted, fontSize: 12)),
          const SizedBox(height: 4),
          SizedBox(
            height: m.backH,
            child: seat.handCount > 0
                ? CardBackView(width: m.backW, label: '${seat.handCount}')
                // No cards: a blank outline holds the same space.
                : EmptySlot(width: m.backW),
          ),
          const SizedBox(height: 4),
          line(
            seat.lastAction ?? '',
            TextStyle(color: ts.textFaint, fontSize: 12),
          ),
          if (m.pileH > 0) ...[const SizedBox(height: 4), ?pile],
        ],
      ),
    );
  }

  /// The name, with the avatar beside it. The avatar fits in the name's
  /// own line, so seats are the same size with or without avatars.
  Widget _nameLine(BuildContext context, GameThemeData theme) {
    // Shrinks to fit rather than losing "(partner)" or a dealer mark.
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        partner ? '${seat.name} (partner)' : seat.name,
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
