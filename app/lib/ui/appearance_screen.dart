import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_ui/ftg_ui.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import '../services/brightness.dart';
import 'brand.dart';

/// Opens the deck, table and avatar settings.
Future<void> openAppearance(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const AppearanceScreen()));

/// Pick a deck (faces and back), a table and an avatar style, with a live
/// preview. Choices apply at once, also to a game in progress, and are
/// kept on this device.
class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: themeSettings,
    builder: (context, _) {
      final current = themeSettings.data;
      return Scaffold(
        appBar: AppBar(title: const Text('Cards and table')),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, box) {
              final pad = box.maxWidth < 600 ? 16.0 : 32.0;
              return ListView(
                padding: EdgeInsets.fromLTRB(pad, pad, pad, pad * 2),
                children: [
                  _heading(
                    context,
                    'App theme',
                    'Light or dark pages and menus. The table keeps its own '
                        'look, below.',
                  ),
                  const _BrightnessPicker(),
                  const SizedBox(height: 32),
                  GameTheme(
                    data: current,
                    child: _TablePreview(key: const ValueKey('preview')),
                  ),
                  _heading(context, 'Deck', 'Card faces and backs.'),
                  _choices([
                    for (final d in GameThemes.decks)
                      _Choice(
                        key: ValueKey('deck-${d.id}'),
                        selected: d.id == current.deck.id,
                        title: d.name,
                        subtitle: d.description,
                        onTap: () => themeSettings.setDeck(d.id),
                        preview: GameTheme(
                          data: GameThemeData(
                            deck: d,
                            table: current.table,
                            avatars: current.avatars,
                          ),
                          child: const _DeckSample(),
                        ),
                      ),
                  ]),
                  _heading(
                    context,
                    'Table',
                    'The play surface, seats and buttons.',
                  ),
                  _choices([
                    for (final t in GameThemes.tables)
                      _Choice(
                        key: ValueKey('table-${t.id}'),
                        selected: t.id == current.table.id,
                        title: t.name,
                        subtitle: t.description,
                        onTap: () => themeSettings.setTable(t.id),
                        preview: GameTheme(
                          data: GameThemeData(
                            deck: current.deck,
                            table: t,
                            avatars: GameThemes.avatarsFor(
                              themeSettings.avatarsId,
                              t,
                            ),
                          ),
                          child: const _TableSample(),
                        ),
                      ),
                  ]),
                  _heading(
                    context,
                    'Avatars',
                    'Shown beside each player\'s name.',
                  ),
                  _choices([
                    _Choice(
                      key: const ValueKey('avatars-table'),
                      selected: themeSettings.avatarsId == null,
                      title: 'Match table',
                      subtitle: 'Whatever the table suggests.',
                      onTap: () => themeSettings.setAvatars(null),
                      preview: _AvatarSample(style: current.table.avatars),
                    ),
                    for (final e in GameThemes.avatars.entries)
                      _Choice(
                        key: ValueKey('avatars-${e.key}'),
                        selected: themeSettings.avatarsId == e.key,
                        title: e.value.name,
                        onTap: () => themeSettings.setAvatars(e.key),
                        preview: _AvatarSample(style: e.value),
                      ),
                  ]),
                  const SizedBox(height: 32),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton(
                      onPressed: themeSettings.isDefault
                          ? null
                          : themeSettings.reset,
                      child: const Text('Use the Folding Table default'),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
    },
  );

  Widget _heading(BuildContext context, String title, String note) => Padding(
    padding: const EdgeInsets.only(top: 32, bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: display(26)),
        const SizedBox(height: 4),
        Text(note, style: TextStyle(color: BrandScheme.of(context).graphite)),
      ],
    ),
  );

  Widget _choices(List<Widget> tiles) =>
      Wrap(spacing: 20, runSpacing: 20, children: tiles);
}

/// Match the device, light or dark (#85).
class _BrightnessPicker extends StatelessWidget {
  const _BrightnessPicker();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: brightnessSetting,
    builder: (context, _) => Align(
      alignment: Alignment.centerLeft,
      child: SegmentedButton<ThemeMode>(
        key: const ValueKey('brightness'),
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(
            value: ThemeMode.system,
            icon: Icon(Icons.brightness_auto_outlined),
            label: Text('Match device'),
          ),
          ButtonSegment(
            value: ThemeMode.light,
            icon: Icon(Icons.light_mode_outlined),
            label: Text('Light'),
          ),
          ButtonSegment(
            value: ThemeMode.dark,
            icon: Icon(Icons.dark_mode_outlined),
            label: Text('Dark'),
          ),
        ],
        selected: {brightnessSetting.mode},
        onSelectionChanged: (s) => brightnessSetting.set(s.first),
      ),
    ),
  );
}

/// One option: a preview on top, its name and a note, and a rule above
/// that turns Table Red when selected (like the game tiles on the home
/// screen).
class _Choice extends StatelessWidget {
  final bool selected;
  final String title;
  final String subtitle;
  final Widget preview;
  final VoidCallback onTap;

  const _Choice({
    super.key,
    required this.selected,
    required this.title,
    this.subtitle = '',
    required this.preview,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final b = BrandScheme.of(context);
    return Semantics(
      selected: selected,
      button: true,
      label: title,
      child: InkWell(
        onTap: onTap,
        hoverColor: b.stone.withValues(alpha: 0.3),
        child: Container(
          width: 220,
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: selected ? b.accent : b.ink,
                width: selected ? 3 : 1,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 120, width: 220, child: preview),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: display(18, color: selected ? b.accent : b.ink),
                    ),
                  ),
                  if (selected) Icon(Icons.check, size: 18, color: b.accent),
                ],
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: b.graphite,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A face and a back on the current table.
class _DeckSample extends StatelessWidget {
  const _DeckSample();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: GameTheme.of(context).style.decoration,
    child: const Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlayingCardView(card: Card(12, Suit.hearts), width: 66),
          SizedBox(width: 10),
          PlayingCardView(card: Card(7, Suit.spades), width: 66),
          SizedBox(width: 10),
          CardBackView(width: 66),
        ],
      ),
    ),
  );
}

/// A table swatch with a seat and a card on it.
class _TableSample extends StatelessWidget {
  const _TableSample();

  @override
  Widget build(BuildContext context) {
    final theme = GameTheme.of(context);
    final s = theme.style;
    return DecoratedBox(
      decoration: s.decoration,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: s.seatActive,
                  border: Border.all(color: s.seatActiveBorder, width: 2),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (theme.avatars.visible) ...[
                          theme.avatars.build(
                            context,
                            player: 'Ada',
                            seat: 1,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          'Ada',
                          style: TextStyle(
                            color: s.text,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '12 pts',
                      style: TextStyle(color: s.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 24,
                      color: s.button,
                      alignment: Alignment.center,
                      child: Text(
                        'Play',
                        style: TextStyle(
                          color: s.onButton,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            const PlayingCardView(
              card: Card(1, Suit.spades),
              width: 56,
              selectable: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _AvatarSample extends StatelessWidget {
  final AvatarStyle style;
  const _AvatarSample({required this.style});

  @override
  Widget build(BuildContext context) => Container(
    color: BrandScheme.of(context).chalk,
    alignment: Alignment.center,
    child: style.visible
        ? Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, n) in const [
                'You',
                'Ada Lovelace',
                'Bot 2',
                'Grace',
                'Alan T',
              ].indexed)
                style.build(context, player: n, seat: i, size: 30),
            ],
          )
        : Text(
            'Names only',
            style: TextStyle(color: BrandScheme.of(context).graphite),
          ),
  );
}

/// A small table: an opponent's seat, the middle of the table and a hand,
/// drawn with the current theme.
class _TablePreview extends StatelessWidget {
  const _TablePreview({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = GameTheme.of(context);
    final s = theme.style;
    Widget seat(String name, int n, int count, {bool active = false}) =>
        Container(
          width: 132,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: active ? s.seatActive : s.seat,
            border: Border.all(
              color: active ? s.seatActiveBorder : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            children: [
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (theme.avatars.visible) ...[
                      theme.avatars.build(
                        context,
                        player: name,
                        seat: n,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: s.text,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '$count cards',
                style: TextStyle(color: s.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              CardBackView(width: 30, label: '$count'),
            ],
          ),
        );
    const hand = [
      Card(1, Suit.spades),
      Card(13, Suit.hearts),
      Card(10, Suit.diamonds),
      Card(7, Suit.clubs),
      Card(4, Suit.hearts),
    ];
    return DecoratedBox(
      decoration: s.decoration,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                seat('Ada Lovelace', 1, 7, active: true),
                seat('Grace', 2, 9),
                seat('Bot 3', 3, 8),
              ],
            ),
            const SizedBox(height: 16),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CardBackView(width: 60, selectable: true),
                SizedBox(width: 12),
                PlayingCardView(card: Card(9, Suit.hearts), width: 60),
                SizedBox(width: 12),
                EmptySlot(width: 60, label: 'Discard'),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Your turn: play a card.',
              style: TextStyle(
                color: s.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 72 / cardAspect + 14,
              width: 72 + 4 * 72 * 0.62,
              child: Stack(
                children: [
                  for (var i = 0; i < hand.length; i++)
                    Positioned(
                      left: i * 72 * 0.62,
                      top: i == 1 || i == 2 ? 0 : 14,
                      child: PlayingCardView(
                        card: hand[i],
                        width: 72,
                        selectable: i == 1 || i == 2,
                        dimmed: !(i == 1 || i == 2),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
