import 'dart:async';
import 'dart:math';

import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_ui/ftg_ui.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// The Solitaire table: a top row (stock, waste, free cells, foundations)
/// and the columns below. Tap a card to send it to the best place, or drag
/// it where you want it. Positions depend only on the screen size and the
/// variant, so nothing moves around during a game.
class SolitaireBoard extends StatefulWidget {
  final TableView view;
  final void Function(String) onMove;

  const SolitaireBoard({super.key, required this.view, required this.onMove});

  @override
  State<SolitaireBoard> createState() => _SolitaireBoardState();
}

class _Drag {
  final String pile;
  final int index;
  const _Drag(this.pile, this.index);
}

class _SolitaireBoardState extends State<SolitaireBoard> {
  Timer? _tick;

  TableView get view => widget.view;
  String get variant => view.extra['variant'] as String? ?? 'klondike';

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !view.over) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  int get _seconds {
    final start = view.extra['startedAt'] as int;
    final end =
        view.extra['finishedAt'] as int? ??
        DateTime.now().millisecondsSinceEpoch;
    return max(0, (end - start) ~/ 1000);
  }

  List<String> get _tableau => [
    for (final p in view.piles)
      if (p.label == 'tableau') p.id,
  ];

  /// Top row: pile id per column slot, null for a gap.
  List<String?> get _topRow => switch (variant) {
    'freecell' => ['c0', 'c1', 'c2', 'c3', 'f0', 'f1', 'f2', 'f3'],
    'spider' => [
      'stock',
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      'done',
    ],
    'yukon' => [null, null, null, 'f0', 'f1', 'f2', 'f3'],
    'golf' => ['stock', 'waste', null, null, null, null, null],
    'pyramid' => ['stock', 'waste', null, null, null, null, 'done'],
    _ => ['stock', 'waste', null, 'f0', 'f1', 'f2', 'f3'],
  };

  /// Variants whose empty columns take only a King.
  bool get _kingsOnly => variant == 'klondike' || variant == 'yukon';

  /// Variants that play cards onto the waste (Golf), or pair them with its
  /// top card (Pyramid).
  bool get _wasteTakes => variant == 'golf' || variant == 'pyramid';

  List<String> get _pyramid => [
    for (final p in view.piles)
      if (p.label == 'pyramid') p.id,
  ];

  List<MoveOption> _movesFrom(String pile, int index) => [
    for (final m in view.moves)
      if (m.pile == pile && m.index == index && m.target != null) m,
  ];

  /// Best place for a tapped card: home first, then onto another card,
  /// then a free cell, then an empty column.
  void _tapCard(String pile, int index) {
    final options = _movesFrom(pile, index);
    if (options.isEmpty) return;
    int rank(MoveOption m) {
      final t = view.pile(m.target!)!;
      if (t.label == 'foundation') return 0;
      if (t.label == 'tableau' && t.cards.isNotEmpty) return 1;
      if (t.label == 'cell') return 2;
      return 3;
    }

    options.sort((a, b) => rank(a) - rank(b));
    widget.onMove(options.first.id);
  }

  void _tapStock() {
    for (final m in view.moves) {
      if (m.pile == 'stock' && m.target == null) return widget.onMove(m.id);
    }
  }

  bool _accepts(_Drag d, String target) => view.moves.any(
    (m) => m.pile == d.pile && m.index == d.index && m.target == target,
  );

  void _drop(_Drag d, String target) {
    for (final m in view.moves) {
      if (m.pile == d.pile && m.index == d.index && m.target == target) {
        return widget.onMove(m.id);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final cols = _topRow.length;
        const gap = 6.0;
        const barH = 56.0;
        // Cards fit the width, and on a short screen (a phone on its side)
        // also the height: the top row and a fanned column must both fit
        // above the bar.
        // The pyramid is five cards tall: its top card and six rows half
        // a card apart, plus a whole card for the bottom row.
        final tall = variant == 'pyramid' ? 5.0 : 3.4;
        final w = min(
          min(120.0, (box.maxWidth - 16 - gap * (cols - 1)) / cols),
          max(24.0, (box.maxHeight - 8 - 16 - barH - 8) / tall * cardAspect),
        );
        final h = w / cardAspect;
        final left = (box.maxWidth - (w * cols + gap * (cols - 1))) / 2;
        double x(int col) => left + col * (w + gap);
        const top = 8.0;
        final tableTop = top + h + 16;
        final columnH = box.maxHeight - tableTop - barH - 8;
        final tableau = _tableau;
        return Stack(
          children: [
            for (var i = 0; i < cols; i++)
              if (_topRow[i] != null)
                Positioned(
                  left: x(i),
                  top: top,
                  child: _topPile(_topRow[i]!, w, h),
                ),
            for (var i = 0; i < tableau.length; i++)
              Positioned(
                left: x(i),
                top: tableTop,
                child: _column(tableau[i], w, h, columnH),
              ),
            // Pyramid rows, top first, so each row overlaps the one above.
            for (final (i, id) in _pyramid.indexed)
              Builder(
                builder: (context) {
                  final (row, at) = _place(i);
                  final rowW = (row + 1) * w + row * gap;
                  return Positioned(
                    left: (box.maxWidth - rowW) / 2 + at * (w + gap),
                    top: tableTop + row * h * 0.5,
                    child: _pyramidCard(id, w, h),
                  );
                },
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: barH,
              child: _bar(context),
            ),
          ],
        );
      },
    );
  }

  /// A drop zone keyed `sol-[id]` for pile [accept] (by default [id]).
  Widget _target(
    String id,
    double w,
    double h,
    Widget child, {
    String? accept,
  }) => DragTarget<_Drag>(
    onWillAcceptWithDetails: (d) => _accepts(d.data, accept ?? id),
    onAcceptWithDetails: (d) => _drop(d.data, accept ?? id),
    builder: (context, candidates, _) => Container(
      key: ValueKey('sol-$id'),
      width: w,
      height: h,
      decoration: candidates.isEmpty
          ? null
          : BoxDecoration(
              borderRadius: BorderRadius.circular(w * 0.1),
              boxShadow: const [
                BoxShadow(
                  color: Color(0xCCFAF8F4),
                  blurRadius: 12,
                  spreadRadius: 2,
                ),
              ],
            ),
      child: child,
    ),
  );

  Widget _topPile(String id, double w, double h) {
    final p = view.pile(id);
    if (p == null) return SizedBox(width: w, height: h);
    if (id == 'stock') {
      final label = variant == 'spider' ? '${(p.count / 10).ceil()}' : null;
      return GestureDetector(
        key: ValueKey('sol-$id'),
        onTap: _tapStock,
        child: p.count > 0
            ? CardBackView(width: w, label: label)
            : EmptySlot(
                width: w,
                label: view.moves.any((m) => m.id == 'recycle') ? '↻' : '',
              ),
      );
    }
    if (id == 'done' && variant != 'spider') {
      // Pyramid: the cards removed so far, with their count. Kings are
      // dropped here.
      return _target(
        'done',
        w,
        h,
        p.cards.isEmpty
            ? EmptySlot(width: w, label: 'K')
            : Stack(
                children: [
                  PlayingCardView(card: p.cards.last.card!, width: w),
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: Text(
                      '${p.count}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
      );
    }
    if (id == 'done') {
      final n = (view.extra['completed'] as int?) ?? 0;
      return SizedBox(
        key: const ValueKey('sol-done'),
        width: w,
        height: h,
        child: n == 0
            ? EmptySlot(width: w, label: '0/8')
            : Stack(
                children: [
                  PlayingCardView(card: p.cards.last.card!, width: w),
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: Text(
                      '$n/8',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
      );
    }
    if (id == 'waste') {
      // Draw 3 shows the top three fanned; only the top one can be played.
      final shown = view.extra['draw'] == 3
          ? min(3, p.cards.length)
          : min(1, p.cards.length);
      final step = w * 0.22;
      final waste = SizedBox(
        key: _wasteTakes ? null : const ValueKey('sol-waste'),
        width: w,
        height: h,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (p.cards.isEmpty) EmptySlot(width: w),
            for (var k = 0; k < shown; k++)
              Positioned(
                left: k * step,
                child: k == shown - 1
                    ? _card(p, p.cards.length - 1, w, h, run: false)
                    : slotView(p.cards[p.cards.length - shown + k], w),
              ),
          ],
        ),
      );
      return _wasteTakes ? _target(id, w, h, waste) : waste;
    }
    final empty = EmptySlot(
      width: w,
      label: p.label == 'foundation' ? 'A' : '',
    );
    return _target(
      id,
      w,
      h,
      p.cards.isEmpty ? empty : _card(p, p.cards.length - 1, w, h, run: false),
    );
  }

  /// Row and place in the row of the pyramid's [k]th card.
  static (int, int) _place(int k) {
    var r = 0;
    while ((r + 1) * (r + 2) ~/ 2 <= k) {
      r++;
    }
    return (r, k - r * (r + 1) ~/ 2);
  }

  /// One place in the pyramid. Every place keeps its spot when emptied.
  Widget _pyramidCard(String id, double w, double h) {
    final p = view.pile(id)!;
    return _target(
      id,
      w,
      h,
      p.cards.isEmpty ? const SizedBox.shrink() : _card(p, 0, w, h, run: false),
    );
  }

  Widget _column(String id, double w, double h, double maxH) {
    final p = view.pile(id)!;
    final n = p.cards.length;
    // Spacing is fixed per column; a column only squeezes itself when it
    // gets too long for the screen, so other columns never move.
    var down = h * 0.12, up = h * 0.4;
    final faceDown = p.cards.takeWhile((c) => !c.faceUp).length;
    final needed = faceDown * down + max(0, n - faceDown - 1) * up + h;
    if (needed > maxH && n > 1) {
      final k = (maxH - h) / (needed - h);
      down *= k;
      up *= k;
    }
    final offsets = <double>[];
    var y = 0.0;
    for (var i = 0; i < n; i++) {
      offsets.add(y);
      y += p.cards[i].faceUp ? up : down;
    }
    return _target(
      id,
      w,
      maxH,
      Stack(
        children: [
          if (n == 0) EmptySlot(width: w, label: _kingsOnly ? 'K' : ''),
          for (var i = 0; i < n; i++)
            Positioned(
              top: offsets[i],
              child: p.cards[i].faceUp
                  ? _card(p, i, w, h, run: true, offsets: offsets)
                  : CardBackView(width: w),
            ),
        ],
      ),
    );
  }

  /// A face-up card you can tap or drag (with the cards on top of it).
  Widget _card(
    PileView p,
    int i,
    double w,
    double h, {
    required bool run,
    List<double>? offsets,
  }) {
    final movable = _movesFrom(p.id, i).isNotEmpty;
    final face = PlayingCardView(card: p.cards[i].card!, width: w);
    if (!movable) return face;
    final cards = run ? p.cards.sublist(i) : [p.cards[i]];
    final base = offsets?[i] ?? 0;
    final runH = run && offsets != null ? offsets.last - base + h : h;
    final runWidget = SizedBox(
      width: w,
      height: runH,
      child: Stack(
        children: [
          for (var k = 0; k < cards.length; k++)
            Positioned(
              top: run && offsets != null ? offsets[i + k] - base : 0,
              child: PlayingCardView(card: cards[k].card!, width: w),
            ),
        ],
      ),
    );
    return Draggable<_Drag>(
      data: _Drag(p.id, i),
      feedback: Material(color: Colors.transparent, child: runWidget),
      childWhenDragging: const SizedBox.shrink(),
      child: GestureDetector(
        onTap: () => _tapCard(p.id, i),
        child: MouseRegion(cursor: SystemMouseCursors.click, child: face),
      ),
    );
  }

  Widget _bar(BuildContext context) {
    final s = _seconds;
    final has = {for (final m in view.moves) m.id};
    final style = GameTheme.of(context).style;
    return Container(
      key: const ValueKey('buttons'),
      color: style.bar,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          // Shrinks on a narrow screen rather than cutting off the clock.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                'Score ${view.extra['score']} · Moves ${view.extra['moves']} · ${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}',
                maxLines: 1,
                style: TextStyle(
                  color: style.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (has.contains('finish'))
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: FilledButton(
                // Fits the bar: the theme's padding is taller than it.
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  minimumSize: const Size(56, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => widget.onMove('finish'),
                child: const Text('Finish'),
              ),
            ),
          IconButton(
            tooltip: 'Undo',
            color: style.text,
            disabledColor: style.textFaint,
            onPressed: has.contains('undo')
                ? () => widget.onMove('undo')
                : null,
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: 'Give up',
            color: style.text,
            disabledColor: style.textFaint,
            onPressed: has.contains('resign') ? _confirmResign : null,
            icon: const Icon(Icons.flag_outlined),
          ),
        ],
      ),
    );
  }

  /// Giving up ends the deal for good, so ask first: the flag sits next to
  /// Undo and is easy to hit by mistake.
  Future<void> _confirmResign() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Give up this game?'),
        content: const Text(
          'This deal will end and you won\'t be able to undo it.',
        ),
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
    if (ok == true && mounted) widget.onMove('resign');
  }
}
