import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_ui/cardhouse_ui.dart';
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
                  if (view.scores.isNotEmpty) _ScoreTable(rows: view.scores),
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
/// the screen size and the number of seats, never on game state, so
/// nothing moves around as chips, actions or piles change. Rotating the
/// device or resizing the window recomputes them.
class _Metrics {
  final double cardW;
  final double seatW;
  final double seatCardW;
  final int seatPileCards;

  _Metrics(BoxConstraints box, int opponents, this.seatPileCards)
    : cardW = min(90.0, max(44.0, box.maxWidth / 11)),
      seatW = opponents == 0
          ? 150
          : ((box.maxWidth - 16 - 8 * (opponents - 1)) / opponents).clamp(
              104.0,
              170.0,
            ),
      seatCardW = min(48.0, max(30.0, box.maxWidth / 22));

  static const nameH = 18.0;
  static const lineH = 15.0;
  double get backW => seatCardW * 0.7;
  double get backH => backW / cardAspect;
  double get pileH =>
      seatPileCards == 0 ? 0 : seatCardW / cardAspect + lineH + 4;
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
}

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
        final m = _Metrics(box, others.length, view.seatPileCards);
        final style = GameTheme.of(context).style;
        final me = view.you >= 0 ? view.seats[view.you] : null;
        final buttons = _MoveEntry.collect([
          for (final mv in view.moves)
            if (mv.card == null && mv.pile == null && mv.id != 'resign') mv,
        ]);
        PileView? ownPile(int seat) =>
            view.piles.where((p) => p.owner == seat).firstOrNull;
        return Column(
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
            Expanded(
              child: Center(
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
                        if (p.owner == null) _pile(context, p, m.cardW),
                    ],
                  ),
                ),
              ),
            ),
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
              height: 44,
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
                  ),
                ),
              ),
            ),
            // Action buttons: room is kept even when there are none, and
            // extra buttons scroll sideways instead of wrapping.
            SizedBox(
              key: const ValueKey('buttons'),
              height: 48,
              child: Center(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      for (final e in buttons)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: e.moves.first.group == null
                              ? FilledButton(
                                  onPressed: () => _run(context, e),
                                  child: Text(e.label),
                                )
                              : FilledButton.tonal(
                                  onPressed: () => _run(context, e),
                                  child: Text(e.label),
                                ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 20,
              child: me == null
                  ? null
                  : Text(
                      '${me.name} · ${me.detail.replaceAll('\n', ' · ')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: style.textMuted),
                    ),
            ),
            _hand(context, box.maxWidth, m),
            const SizedBox(height: 8),
          ],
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

  Widget _pile(BuildContext context, PileView p, double w) {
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
              height: 16,
              child: Text(
                p.layout == PileLayout.stack && p.count > 1
                    ? '${p.label} (${p.count})'
                    : p.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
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
    final cardH = m.seatCardW / cardAspect;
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
                      m.seatCardW,
                      max(pileWidth(p, m.seatCardW), m.seatCardW),
                    ),
                  ),
                ),
                SizedBox(
                  height: _Metrics.lineH + 4,
                  child: Text(
                    p.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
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
    Widget line(String text, TextStyle style, double h, {int lines = 1}) =>
        SizedBox(
          height: h,
          width: double.infinity,
          child: Text(
            text,
            textAlign: TextAlign.center,
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        );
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
          line(
            seat.detail,
            TextStyle(color: ts.textMuted, fontSize: 12, height: 1.2),
            2 * _Metrics.lineH,
            lines: 2,
          ),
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
            _Metrics.lineH,
          ),
          if (m.pileH > 0) ...[const SizedBox(height: 4), ?pile],
        ],
      ),
    );
  }

  /// The name, with the avatar beside it. The avatar fits in the name's
  /// own line, so seats are the same size with or without avatars.
  Widget _nameLine(BuildContext context, GameThemeData theme) {
    final text = Text(
      partner ? '${seat.name} (partner)' : seat.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: theme.style.text, fontWeight: FontWeight.bold),
    );
    return SizedBox(
      height: _Metrics.nameH,
      width: double.infinity,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (theme.avatars.visible) ...[
            theme.avatars.build(
              context,
              player: seat.name,
              seat: seat.seat,
              size: _Metrics.nameH,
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
