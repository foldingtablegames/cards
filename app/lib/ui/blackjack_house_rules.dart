import 'dart:math';
import 'dart:convert';

import 'package:ftg_games/ftg_games.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

const _prefsKey = 'ftg.blackjackRules';

/// Blackjack's house rules the player last picked, as options for
/// [Blackjack.fromOptions]; empty for standard rules.
Future<Map<String, Object?>> loadBlackjackRules() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null) return const {};
    final j = (jsonDecode(raw) as Map).cast<String, Object?>();
    // Anything that no longer reads as valid rules falls back to standard.
    Blackjack.fromOptions(const ['x'], Random(), j);
    return j;
  } catch (_) {
    return const {};
  }
}

Future<void> saveBlackjackRules(Map<String, Object?> options) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(options));
  } catch (_) {}
}

/// Blackjack's house rules: how many decks are in the shoe and when it is
/// shuffled (#49). Shown on the game page; the rules apply to games against
/// the computer and tables you host.
class BlackjackHouseRules extends StatelessWidget {
  final Map<String, Object?> options;
  final ValueChanged<Map<String, Object?>> onChanged;

  const BlackjackHouseRules({
    super.key,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final decks = options['decks'] as int? ?? 1;
    final shuffle = BlackjackShuffle.values.firstWhere(
      (m) => m.name == options['shuffle'],
      orElse: () => BlackjackShuffle.whenLow,
    );
    void set({int? d, BlackjackShuffle? s}) {
      final nd = d ?? decks, ns = s ?? shuffle;
      onChanged({
        if (nd != 1) 'decks': nd,
        if (ns != BlackjackShuffle.whenLow) 'shuffle': ns.name,
      });
    }

    final small = Theme.of(context).textTheme.bodySmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: options.isEmpty ? null : () => onChanged(const {}),
            child: const Text('Reset to standard'),
          ),
        ),
        const Text('Decks in the shoe'),
        const SizedBox(height: 6),
        SegmentedButton<int>(
          key: const ValueKey('bjDecks'),
          segments: [
            for (final d in Blackjack.deckChoices)
              ButtonSegment(value: d, label: Text('$d')),
          ],
          selected: {decks},
          onSelectionChanged: (s) => set(d: s.first),
        ),
        const SizedBox(height: 16),
        const Text('Shuffle'),
        RadioGroup<BlackjackShuffle>(
          groupValue: shuffle,
          onChanged: (s) => set(s: s),
          child: Column(
            children: [
              for (final (mode, title, detail) in [
                (
                  BlackjackShuffle.whenLow,
                  'When the shoe runs low',
                  'Standard: only when too few cards are left for a round.',
                ),
                (
                  BlackjackShuffle.everyHand,
                  'Every hand',
                  'Every card goes back in the shoe before each deal.',
                ),
                (
                  BlackjackShuffle.cutCard,
                  'At the cut card',
                  'Three quarters of the way through the shoe, as casinos do.',
                ),
              ])
                RadioListTile<BlackjackShuffle>(
                  key: ValueKey('bjShuffle-${mode.name}'),
                  contentPadding: EdgeInsets.zero,
                  value: mode,
                  title: Text(title),
                  subtitle: Text(detail, style: small),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
