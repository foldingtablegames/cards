import 'package:ftg_games/ftg_games.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// Development and release-candidate builds only (#96): pick and tweak the
/// play style of each computer player before a poker game starts.
///
/// [seats] are the computer seats with their names. [overrides] holds the
/// seats changed from [book]'s rotation; [onChanged] gets the new map.
class PlayStyleEditor extends StatelessWidget {
  final PlayStyleBook book;
  final List<(int, String)> seats;
  final Map<int, PlayStyle> overrides;
  final ValueChanged<Map<int, PlayStyle>> onChanged;

  const PlayStyleEditor({
    super.key,
    required this.book,
    required this.seats,
    required this.overrides,
    required this.onChanged,
  });

  PlayStyle _styleFor(int seat) => overrides[seat] ?? book.forSeat(seat);

  void _set(int seat, PlayStyle style) {
    final next = {...overrides};
    // Back to the seat's usual style: drop the override.
    if (style == book.forSeat(seat)) {
      next.remove(seat);
    } else {
      next[seat] = style;
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Shown only on development and test copies. Changes apply to this '
          'game against the computer, not to online tables.',
          style: theme.textTheme.bodySmall,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: const ValueKey('stylesReset'),
            onPressed: overrides.isEmpty ? null : () => onChanged(const {}),
            child: const Text('Reset all'),
          ),
        ),
        for (final (seat, name) in seats) _seat(context, seat, name),
      ],
    );
  }

  Widget _seat(BuildContext context, int seat, String name) {
    final theme = Theme.of(context);
    final style = _styleFor(seat);
    final template = book.styles[style.id];
    final tweaked = template != null && style != template;
    return ExpansionTile(
      key: ValueKey('styleSeat$seat'),
      tilePadding: EdgeInsets.zero,
      title: Row(
        children: [
          Expanded(child: Text(name, overflow: TextOverflow.ellipsis)),
          DropdownButton<String>(
            key: ValueKey('stylePick$seat'),
            value: book.styles.containsKey(style.id) ? style.id : null,
            hint: Text(style.name),
            items: [
              for (final s in book.styles.values)
                DropdownMenuItem(value: s.id, child: Text(s.name)),
            ],
            onChanged: (id) {
              if (id != null) _set(seat, book.styles[id]!);
            },
          ),
        ],
      ),
      subtitle: Text(
        [
          if (tweaked) 'Tweaked.',
          if (style.description.isNotEmpty) style.description,
        ].join(' '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      children: [
        for (final entry in playStyleCategories.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(entry.value, style: theme.textTheme.labelLarge),
          ),
          for (final a in playStyleAttributes)
            if (a.category == entry.key) _slider(context, seat, style, a),
        ],
        if (tweaked)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => _set(seat, template),
              child: Text('Back to ${template.name}'),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _slider(
    BuildContext context,
    int seat,
    PlayStyle style,
    PlayStyleAttribute a,
  ) {
    final v = style[a.key];
    return Tooltip(
      message: '0: ${a.low}\n1: ${a.high}',
      child: Row(
        children: [
          SizedBox(width: 130, child: Text(a.label)),
          Expanded(
            child: Slider(
              key: ValueKey('styleSlider$seat-${a.key}'),
              value: v,
              divisions: 20,
              label: v.toStringAsFixed(2),
              onChanged: (x) => _set(seat, style.copyWith(values: {a.key: x})),
            ),
          ),
          SizedBox(
            width: 36,
            child: Text(v.toStringAsFixed(2), textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}
