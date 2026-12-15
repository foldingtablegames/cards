import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import '../session/game_session.dart';
import 'cards.dart';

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
        return Scaffold(
          backgroundColor: feltColor,
          appBar: AppBar(
            title: Text(widget.title),
            actions: [
              if (view != null && view.scores.isNotEmpty)
                IconButton(
                  tooltip: 'Scores',
                  icon: const Icon(Icons.leaderboard_outlined),
                  onPressed: () => _showScores(context, view),
                ),
              if (view != null)
                IconButton(
                  tooltip: 'Game log',
                  icon: const Icon(Icons.history),
                  onPressed: () => _showLog(context, view),
                ),
            ],
          ),
          body: view == null
              ? Center(
                  child: Text(
                    widget.session.error ?? 'Dealing…',
                    style: const TextStyle(color: Colors.white),
                  ),
                )
              : Stack(
                  children: [
                    _Table(view: view, onMove: widget.session.play),
                    if (view.over) _gameOver(context, view),
                  ],
                ),
        );
      },
    );
  }

  Widget _gameOver(BuildContext context, TableView view) => Align(
    alignment: Alignment.center,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Material(
        elevation: 8,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                view.status,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              if (view.scores.isNotEmpty) _ScoreTable(rows: view.scores),
              for (final n in widget.session.resultNotes)
                Padding(padding: const EdgeInsets.only(top: 4), child: Text(n)),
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
    if (moves.length == 1) return onMove(moves.single.id);
    final id = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final m in moves)
              ListTile(
                title: Text(m.label),
                onTap: () => Navigator.pop(ctx, m.id),
              ),
          ],
        ),
      ),
    );
    if (id != null) onMove(id);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final cardW = min(90.0, max(44.0, box.maxWidth / 11));
        final smallW = cardW * 0.72;
        final others = [
          for (final s in view.seats)
            if (s.seat != view.you) s,
        ];
        final me = view.you >= 0 ? view.seats[view.you] : null;
        final buttons = [
          for (final m in view.moves)
            if (m.card == null && m.pile == null) m,
        ];
        return Column(
          children: [
            // Opponents.
            Padding(
              padding: const EdgeInsets.all(8),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in others)
                    _SeatChip(
                      seat: s,
                      piles: view.piles
                          .where((p) => p.owner == s.seat)
                          .toList(),
                      cardW: smallW,
                      pileBuilder: (p) => _pile(context, p, smallW),
                    ),
                ],
              ),
            ),
            // Middle of the table.
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      for (final p in view.piles)
                        if (p.owner == null) _pile(context, p, cardW),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Text(
                view.status,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (buttons.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final m in buttons)
                      m.group == null
                          ? FilledButton(
                              onPressed: () => onMove(m.id),
                              child: Text(m.label),
                            )
                          : FilledButton.tonal(
                              onPressed: () => onMove(m.id),
                              child: Text(m.label),
                            ),
                  ],
                ),
              ),
            if (me != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${me.name} · ${me.detail}',
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
            if (me != null && view.piles.any((p) => p.owner == view.you))
              Wrap(
                spacing: 8,
                children: [
                  for (final p in view.piles)
                    if (p.owner == view.you) _pile(context, p, smallW),
                ],
              ),
            _hand(context, box.maxWidth, cardW),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }

  Widget _hand(BuildContext context, double maxWidth, double cardW) {
    final hand = view.hand;
    if (hand.isEmpty) return SizedBox(height: cardW / cardAspect);
    final avail = maxWidth - 24;
    final step = hand.length == 1
        ? cardW
        : min(cardW * 0.62, (avail - cardW) / (hand.length - 1));
    return SizedBox(
      height: cardW / cardAspect + 14,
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

  Widget _pile(BuildContext context, PileView p, double w) {
    final whole = _movesForPile(
      p.id,
      null,
    ).where((m) => m.index == null).toList();
    Widget content;
    if (p.cards.isEmpty) {
      content = EmptySlot(width: w);
    } else if (p.layout == PileLayout.stack) {
      content = slotView(p.cards.last, w, selectable: whole.isNotEmpty);
    } else {
      final step = p.layout == PileLayout.fan ? w * 0.35 : w + 4;
      content = SizedBox(
        height: w / cardAspect,
        width: step * (p.cards.length - 1) + w,
        child: Stack(
          children: [
            for (var i = 0; i < p.cards.length; i++)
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
    return GestureDetector(
      onTap: whole.isEmpty ? null : () => _choose(context, whole),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          content,
          const SizedBox(height: 2),
          Text(
            p.layout == PileLayout.stack && p.count > 0
                ? '${p.label} (${p.count})'
                : p.label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _SeatChip extends StatelessWidget {
  final SeatView seat;
  final List<PileView> piles;
  final double cardW;
  final Widget Function(PileView) pileBuilder;

  const _SeatChip({
    required this.seat,
    required this.piles,
    required this.cardW,
    required this.pileBuilder,
  });

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: seat.toAct ? 0.35 : 0.18),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: seat.toAct ? const Color(0xFFFFC107) : Colors.transparent,
        width: 2,
      ),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          seat.name,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (seat.detail.isNotEmpty)
          Text(
            seat.detail,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        if (seat.handCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: CardBackView(width: cardW * 0.6, label: '${seat.handCount}'),
          ),
        if (seat.lastAction != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              seat.lastAction!,
              style: const TextStyle(color: Color(0xFFFFE082), fontSize: 12),
            ),
          ),
        for (final p in piles)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: pileBuilder(p),
          ),
      ],
    ),
  );
}
