import 'dart:math';

import 'package:cardhouse_ui/cardhouse_ui.dart' as ui;
import 'package:material_ui/material_ui.dart' hide Card;

import '../ai/computer_player.dart';
import '../engine/engine.dart';
import 'game_controller.dart';
import 'playing_card.dart';

/// The game table for a match against the computer.
class GameScreen extends StatefulWidget {
  final GameRules rules;
  final Difficulty difficulty;

  /// For tests: a pre-built controller.
  final GameController? controller;

  const GameScreen({
    super.key,
    required this.rules,
    required this.difficulty,
    this.controller,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final GameController c =
      widget.controller ??
      GameController(rules: widget.rules, difficulty: widget.difficulty);

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final m = c.match;
        final narrow = MediaQuery.sizeOf(context).width <= 520;
        final theme = ui.GameTheme.of(context);
        final style = theme.style;
        return Scaffold(
          backgroundColor: style.background,
          appBar: AppBar(
            title: Text(
              'You ${m.scores[humanSeat]}  ·  ${narrow ? 'CPU' : 'Computer'} ${m.scores[computerSeat]}',
              key: const Key('scoreline'),
            ),
            actions: [
              if (MediaQuery.sizeOf(context).width > 520)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      'to ${c.rules.targetScore} · ${c.difficulty.name}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Score history',
                icon: const Icon(Icons.list_alt),
                onPressed: () => _showHistory(context),
              ),
              if (!m.isOver && !c.hand.isFinished)
                IconButton(
                  key: const Key('giveUp'),
                  tooltip: 'Give up',
                  icon: const Icon(Icons.flag_outlined),
                  onPressed: _confirmGiveUp,
                ),
            ],
          ),
          body: Theme(
            data: theme.tableMaterialTheme(Theme.of(context)),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  final cardW = (min(
                    box.maxWidth / 6,
                    box.maxHeight / 6.2,
                  )).clamp(44.0, 96.0);
                  // On a short screen (a phone on its side) the table can't
                  // all fit, so it scrolls instead of running off the bottom.
                  final short = box.maxHeight < cardW / cardAspect * 3 + 260;
                  final table = Column(
                    children: [
                      const SizedBox(height: 8),
                      _opponentArea(cardW, box.maxWidth),
                      if (short)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: _centerArea(cardW),
                        )
                      else
                        Expanded(child: _centerArea(cardW)),
                      _playerArea(cardW, box.maxWidth),
                      const SizedBox(height: 8),
                    ],
                  );
                  return Stack(
                    children: [
                      if (short)
                        SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: box.maxHeight,
                            ),
                            child: table,
                          ),
                        )
                      else
                        table,
                      if (c.resigned)
                        Positioned.fill(child: _GaveUpPanel())
                      else if (c.hand.isFinished)
                        Positioned.fill(child: _ResultPanel(controller: c)),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  /// Giving up ends the match for good, so ask first: the flag sits next
  /// to Score history and is easy to hit by mistake.
  Future<void> _confirmGiveUp() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Give up this match?'),
        content: const Text(
          'The computer will win and the score will not be kept.',
        ),
        actions: [
          TextButton(
            key: const Key('resign-cancel'),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep playing'),
          ),
          FilledButton(
            key: const Key('resign-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Give up'),
          ),
        ],
      ),
    );
    if (ok == true) c.giveUp();
  }

  Widget _opponentArea(double cardW, double width) {
    final n = c.hand.hand(computerSeat).length;
    final w = cardW * 0.75;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          c.computerThinking ? 'Computer is thinking…' : 'Computer',
          style: TextStyle(color: ui.GameTheme.of(context).style.textMuted),
        ),
        const SizedBox(height: 4),
        _Fan(
          width: min(width - 32, n * w * 0.6 + w),
          cardWidth: w,
          children: [for (var i = 0; i < n; i++) CardBack(width: w)],
        ),
      ],
    );
  }

  Widget _centerArea(double cardW) {
    final h = c.hand;
    final humanDraw = c.isHumanTurn && h.phase == HandPhase.draw;
    final offer = c.isHumanTurn && h.phase == HandPhase.upcardOffer;
    final top = h.topDiscard;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Pile(
              key: const Key('stock'),
              label: 'Stock',
              active: humanDraw && h.canDrawStock,
              onTap: c.drawStock,
              child: h.stockCount > 0
                  ? CardBack(width: cardW, label: '${h.stockCount}')
                  : EmptyPile(width: cardW, label: 'Empty'),
            ),
            SizedBox(width: cardW * 0.5),
            DragTarget<Card>(
              onWillAcceptWithDetails: (d) =>
                  c.isHumanTurn &&
                  h.phase == HandPhase.discard &&
                  h.legalDiscards().contains(d.data),
              onAcceptWithDetails: (d) => c.discard(d.data),
              builder: (context, candidates, _) => _Pile(
                key: const Key('discardPile'),
                label: 'Discard',
                active:
                    (humanDraw && h.canDrawDiscard) ||
                    offer ||
                    candidates.isNotEmpty,
                onTap: offer ? c.takeUpcard : c.drawDiscard,
                child: top == null
                    ? EmptyPile(width: cardW, label: 'Discard')
                    : PlayingCard(card: top, width: cardW),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            c.status,
            key: const Key('status'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ui.GameTheme.of(context).style.text,
              fontSize: 16,
            ),
          ),
        ),
        const SizedBox(height: 8),
        _actions(),
      ],
    );
  }

  Widget _actions() {
    final h = c.hand;
    if (!c.isHumanTurn) return const SizedBox(height: 40);
    final buttons = <Widget>[];
    if (h.phase == HandPhase.upcardOffer) {
      buttons.addAll([
        FilledButton(
          key: const Key('takeUpcard'),
          onPressed: c.takeUpcard,
          child: Text('Take ${h.topDiscard}'),
        ),
        OutlinedButton(
          key: const Key('passUpcard'),
          style: OutlinedButton.styleFrom(
            foregroundColor: ui.GameTheme.of(context).style.text,
          ),
          onPressed: c.passUpcard,
          child: const Text('Pass'),
        ),
      ]);
    } else if (h.phase == HandPhase.discard) {
      final sel = c.selected;
      if (h.canDeclareBigGin) {
        buttons.add(
          FilledButton(
            key: const Key('bigGin'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.amber.shade800,
            ),
            onPressed: c.declareBigGin,
            child: const Text('Big Gin!'),
          ),
        );
      }
      if (sel == null) {
        final canKnock = h.legalDiscards().any(h.canKnockWith);
        final style = ui.GameTheme.of(context).style;
        buttons.add(
          Text(
            canKnock
                ? 'You can knock! Select the card to discard face down.'
                : 'Tap a card to select it, or drag it to the discard pile.',
            style: TextStyle(
              color: canKnock ? style.highlight : style.textMuted,
            ),
          ),
        );
      } else {
        final dw = h.deadwoodAfterDiscard(sel);
        buttons.add(
          FilledButton(
            key: const Key('discard'),
            onPressed: h.legalDiscards().contains(sel)
                ? () => c.discard(sel)
                : null,
            child: Text('Discard $sel'),
          ),
        );
        if (c.canKnockWith(sel)) {
          buttons.add(
            FilledButton(
              key: const Key('knock'),
              style: FilledButton.styleFrom(
                backgroundColor: dw == 0
                    ? Colors.amber.shade800
                    : Colors.deepOrange,
              ),
              onPressed: () => c.knock(sel),
              child: Text(dw == 0 ? 'Gin!' : 'Knock ($dw)'),
            ),
          );
        }
      }
    }
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: buttons,
    );
  }

  Widget _playerArea(double cardW, double width) {
    final a = c.humanAnalysis;
    final (cards, groups) = arrangeHand(a);
    final h = c.hand;
    final canAct = c.isHumanTurn && h.phase == HandPhase.discard;
    final legal = canAct ? h.legalDiscards().toSet() : const <Card>{};
    final fanWidth = min(width - 16, cards.length * cardW * 1.08);
    return Column(
      children: [
        Text(
          a.isGin
              ? 'Your melds: gin!'
              : 'Deadwood: ${a.deadwoodValue}'
                    '${h.knockLimit > 0 ? ' (knock at ${h.knockLimit})' : ' (gin only)'}',
          key: const Key('deadwood'),
          style: TextStyle(color: ui.GameTheme.of(context).style.textMuted),
        ),
        const SizedBox(height: 4),
        _Fan(
          width: fanWidth,
          cardWidth: cardW,
          liftedIndex: c.selected == null ? null : cards.indexOf(c.selected!),
          children: [
            for (var i = 0; i < cards.length; i++)
              _HandCard(
                key: ValueKey('hand-${cards[i].code}'),
                card: cards[i],
                width: cardW,
                selected: cards[i] == c.selected,
                highlighted: cards[i] == c.lastDrawn,
                meldColor: groups[i] >= 0
                    ? meldColors[groups[i] % meldColors.length]
                    : null,
                draggable: legal.contains(cards[i]),
                onTap: canAct ? () => c.select(cards[i]) : null,
              ),
          ],
        ),
      ],
    );
  }

  void _showHistory(BuildContext context) {
    final m = c.match;
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Score history'),
        content: SizedBox(
          width: 360,
          child: m.history.isEmpty
              ? const Text('No hands finished yet.')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (var i = 0; i < m.history.length; i++)
                      ListTile(
                        dense: true,
                        leading: Text('${i + 1}'),
                        title: Text(describeResult(m.history[i])),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

/// Lays cards out in an overlapping row that fits [width].
class _Fan extends StatelessWidget {
  final double width;
  final double cardWidth;
  final List<Widget> children;
  final int? liftedIndex;

  const _Fan({
    required this.width,
    required this.cardWidth,
    required this.children,
    this.liftedIndex,
  });

  @override
  Widget build(BuildContext context) {
    final n = children.length;
    final lift = cardWidth * 0.18;
    final step = n <= 1
        ? 0.0
        : min(cardWidth * 1.08, (width - cardWidth) / (n - 1));
    final total = n == 0 ? 0.0 : cardWidth + step * (n - 1);
    return SizedBox(
      width: total,
      height: cardWidth / cardAspect + lift,
      child: Stack(
        children: [
          for (var i = 0; i < n; i++)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 150),
              left: step * i,
              top: i == liftedIndex ? 0 : lift,
              child: children[i],
            ),
        ],
      ),
    );
  }
}

class _HandCard extends StatelessWidget {
  final Card card;
  final double width;
  final bool selected;
  final bool highlighted;
  final Color? meldColor;
  final bool draggable;
  final VoidCallback? onTap;

  const _HandCard({
    super.key,
    required this.card,
    required this.width,
    required this.selected,
    required this.highlighted,
    required this.meldColor,
    required this.draggable,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final face = PlayingCard(
      card: card,
      width: width,
      selected: selected,
      highlighted: highlighted,
      meldColor: meldColor,
    );
    final tappable = GestureDetector(onTap: onTap, child: face);
    if (!draggable) return tappable;
    return Draggable<Card>(
      data: card,
      feedback: Material(
        color: Colors.transparent,
        child: PlayingCard(card: card, width: width, selected: true),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: face),
      child: tappable,
    );
  }
}

class _Pile extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  final Widget child;

  const _Pile({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: active ? onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: active
                    ? ui.GameTheme.of(context).style.highlight
                    : Colors.transparent,
                width: 3,
              ),
            ),
            child: MouseRegion(
              cursor: active ? SystemMouseCursors.click : MouseCursor.defer,
              child: child,
            ),
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: ui.GameTheme.of(context).style.textMuted,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

/// Shown over the table when a hand ends.
class _ResultPanel extends StatelessWidget {
  final GameController controller;
  const _ResultPanel({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final r = c.hand.result!;
    final m = c.match;
    final text = Theme.of(context).textTheme;
    return Container(
      color: Colors.black54,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Material(
          borderRadius: BorderRadius.circular(16),
          color: Theme.of(context).colorScheme.surface,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  describeResult(r),
                  key: const Key('resultText'),
                  textAlign: TextAlign.center,
                  style: text.titleLarge,
                ),
                const SizedBox(height: 16),
                _seatSummary(context, computerSeat, r),
                const SizedBox(height: 12),
                _seatSummary(context, humanSeat, r),
                if (r.layoffs.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${seatName(r.defender)} laid off ${r.layoffs.map((l) => l.card).join(' ')}.',
                    style: text.bodyMedium,
                  ),
                ],
                if (c.hand.multiplier > 1)
                  Text('Spade upcard: points doubled.', style: text.bodyMedium),
                const Divider(height: 32),
                Text(
                  'Score: You ${m.scores[humanSeat]}  ·  Computer ${m.scores[computerSeat]}',
                  style: text.titleMedium,
                ),
                const SizedBox(height: 16),
                if (m.isOver)
                  _MatchOver(controller: c)
                else
                  FilledButton(
                    key: const Key('nextHand'),
                    onPressed: c.nextHand,
                    child: const Text('Next hand'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _seatSummary(BuildContext context, int seat, HandResult r) {
    final a = r.analyses[seat];
    final (cards, groups) = arrangeHand(a);
    final isKnocker = r.knocker == seat;
    final melds = isKnocker && r.knockerMelds.isNotEmpty
        ? r.knockerMelds
        : a.melds;
    final laidOff = {for (final l in r.layoffs) l.card};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${seatName(seat)}${isKnocker ? ' (knocked)' : ''}: deadwood ${a.deadwoodValue}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            if (isKnocker)
              for (var i = 0; i < melds.length; i++)
                for (final card in melds[i].cards)
                  PlayingCard(
                    card: card,
                    width: 40,
                    meldColor: meldColors[i % meldColors.length],
                    highlighted: laidOff.contains(card),
                  )
            else
              for (var i = 0; i < cards.length; i++)
                PlayingCard(
                  card: cards[i],
                  width: 40,
                  meldColor: groups[i] >= 0
                      ? meldColors[groups[i] % meldColors.length]
                      : null,
                ),
            if (isKnocker)
              for (final card in a.deadwood) PlayingCard(card: card, width: 40),
          ],
        ),
      ],
    );
  }
}

/// Shown over the table when the player gives the match up.
class _GaveUpPanel extends StatelessWidget {
  const _GaveUpPanel();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      color: Colors.black54,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12),
      child: Material(
        borderRadius: BorderRadius.circular(16),
        color: Theme.of(context).colorScheme.surface,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'You gave up the match.',
                key: const Key('gaveUpText'),
                style: text.titleLarge,
              ),
              const SizedBox(height: 8),
              Text('The computer wins.', style: text.titleMedium),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('newGame'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('New game'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MatchOver extends StatelessWidget {
  final GameController controller;
  const _MatchOver({required this.controller});

  @override
  Widget build(BuildContext context) {
    final m = controller.match;
    final s = m.summary();
    final r = controller.rules;
    final text = Theme.of(context).textTheme;
    final won = s.winner == humanSeat;
    return Column(
      children: [
        Text(
          won ? 'You win the match!' : 'The computer wins the match.',
          key: const Key('matchResult'),
          style: text.headlineSmall,
        ),
        const SizedBox(height: 8),
        DataTable(
          columns: const [
            DataColumn(label: Text('')),
            DataColumn(label: Text('You'), numeric: true),
            DataColumn(label: Text('Computer'), numeric: true),
          ],
          rows: [
            DataRow(
              cells: [
                const DataCell(Text('Hand points')),
                DataCell(Text('${m.scores[0]}')),
                DataCell(Text('${m.scores[1]}')),
              ],
            ),
            DataRow(
              cells: [
                Text('Hands won × ${r.boxBonus}'),
                Text('${m.handsWon[0] * r.boxBonus}'),
                Text('${m.handsWon[1] * r.boxBonus}'),
              ].map(DataCell.new).toList(),
            ),
            DataRow(
              cells: [
                const Text('Game bonus'),
                Text(s.winner == 0 ? '${r.gameBonus}' : '0'),
                Text(s.winner == 1 ? '${r.gameBonus}' : '0'),
              ].map(DataCell.new).toList(),
            ),
            if (s.shutout && r.shutoutDoubles)
              DataRow(
                cells: [
                  const DataCell(Text('Shutout')),
                  DataCell(Text(s.winner == 0 ? '×2' : '')),
                  DataCell(Text(s.winner == 1 ? '×2' : '')),
                ],
              ),
            DataRow(
              cells: [
                const Text(
                  'Total',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  '${s.totals[0]}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  '${s.totals[1]}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ].map(DataCell.new).toList(),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('newGame'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('New game'),
        ),
      ],
    );
  }
}
