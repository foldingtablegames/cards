import 'dart:convert';

import 'package:gin_rummy/engine/rules.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

/// Where the last house rules are kept. The key is the one Gin Rummy's own
/// setup screen used, so players keep the rules they had picked.
const _prefsKey = 'newGameSettings';

/// The house rules the player last picked, or standard rules.
Future<GameRules> loadGinRules() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null) return GameRules.standard;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return GameRules.fromJson(j['rules'] as Map<String, dynamic>);
  } catch (_) {
    // Settings are a convenience; ignore anything unreadable.
    return GameRules.standard;
  }
}

Future<void> saveGinRules(GameRules rules) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode({'rules': rules.toJson()}));
  } catch (_) {}
}

/// Gin Rummy's house rules: knocking, melds and scoring. Shown on the game
/// page; the rules apply to games against the computer and tables you host.
class GinHouseRules extends StatelessWidget {
  final GameRules rules;
  final ValueChanged<GameRules> onChanged;

  const GinHouseRules({
    super.key,
    required this.rules,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final r = rules;
    void set(GameRules x) => onChanged(x);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: r == GameRules.standard
                ? null
                : () => set(GameRules.standard),
            child: const Text('Reset to standard'),
          ),
        ),
        _section(context, 'Knocking'),
        SwitchListTile(
          title: const Text('Straight Gin'),
          subtitle: const Text('No knocking. Only gin ends a hand.'),
          value: r.straightGin,
          onChanged: (v) =>
              set(r.copyWith(straightGin: v, oklahoma: v ? false : null)),
        ),
        SwitchListTile(
          title: const Text('Oklahoma Gin'),
          subtitle: const Text(
            'The first upcard sets the knock limit (Ace means gin only). '
            'A spade upcard doubles the hand.',
          ),
          value: r.oklahoma,
          onChanged: (v) =>
              set(r.copyWith(oklahoma: v, straightGin: v ? false : null)),
        ),
        ListTile(
          enabled: !r.straightGin && !r.oklahoma,
          title: Text('Knock limit: ${r.knockLimit}'),
          subtitle: Slider(
            value: r.knockLimit.toDouble(),
            min: 0,
            max: 10,
            divisions: 10,
            label: '${r.knockLimit}',
            onChanged: r.straightGin || r.oklahoma
                ? null
                : (v) => set(r.copyWith(knockLimit: v.round())),
          ),
        ),
        _section(context, 'Melds'),
        SwitchListTile(
          title: const Text('Ace high in runs'),
          subtitle: const Text('Allow Q-K-A as well as A-2-3.'),
          value: r.aceHighRuns,
          onChanged: (v) => set(r.copyWith(aceHighRuns: v)),
        ),
        SwitchListTile(
          title: const Text('Round the corner'),
          subtitle: const Text('Runs may wrap, like K-A-2.'),
          value: r.roundTheCorner,
          onChanged: (v) => set(r.copyWith(roundTheCorner: v)),
        ),
        SwitchListTile(
          title: const Text('Lay-offs'),
          subtitle: const Text(
            "Defender may add cards to the knocker's melds.",
          ),
          value: r.layoffsAllowed,
          onChanged: (v) => set(r.copyWith(layoffsAllowed: v)),
        ),
        SwitchListTile(
          title: const Text("Can't discard your pickup"),
          subtitle: const Text(
            'A card taken from the discard pile cannot be thrown back the '
            'same turn.',
          ),
          value: r.noImmediateDiscardOfPickup,
          onChanged: (v) => set(r.copyWith(noImmediateDiscardOfPickup: v)),
        ),
        _section(context, 'Scoring'),
        _numberTile('Play to', r.targetScore, const [
          50,
          100,
          150,
          200,
          250,
        ], (v) => set(r.copyWith(targetScore: v))),
        _numberTile('Gin bonus', r.ginBonus, const [
          10,
          20,
          25,
          30,
        ], (v) => set(r.copyWith(ginBonus: v))),
        _numberTile('Undercut bonus', r.undercutBonus, const [
          10,
          20,
          25,
          30,
        ], (v) => set(r.copyWith(undercutBonus: v))),
        SwitchListTile(
          title: const Text('Big Gin'),
          subtitle: Text(
            'All 11 cards melded after drawing scores ${r.bigGinBonus} plus '
            'deadwood.',
          ),
          value: r.bigGinAllowed,
          onChanged: (v) => set(r.copyWith(bigGinAllowed: v)),
        ),
        if (r.bigGinAllowed)
          _numberTile('Big Gin bonus', r.bigGinBonus, const [
            31,
            50,
          ], (v) => set(r.copyWith(bigGinBonus: v))),
        _numberTile('Bonus per hand won', r.boxBonus, const [
          0,
          20,
          25,
        ], (v) => set(r.copyWith(boxBonus: v))),
        _numberTile('Game bonus', r.gameBonus, const [
          0,
          100,
        ], (v) => set(r.copyWith(gameBonus: v))),
        SwitchListTile(
          title: const Text('Shutout doubles'),
          subtitle: const Text(
            "Double the winner's total if the loser scored nothing.",
          ),
          value: r.shutoutDoubles,
          onChanged: (v) => set(r.copyWith(shutoutDoubles: v)),
        ),
        ListTile(
          title: const Text('Next dealer'),
          trailing: DropdownButton<DealerRotation>(
            value: r.dealerRotation,
            onChanged: (v) => set(r.copyWith(dealerRotation: v)),
            items: const [
              DropdownMenuItem(
                value: DealerRotation.alternate,
                child: Text('Alternate'),
              ),
              DropdownMenuItem(
                value: DealerRotation.winnerDeals,
                child: Text('Winner deals'),
              ),
              DropdownMenuItem(
                value: DealerRotation.loserDeals,
                child: Text('Loser deals'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      title,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );

  Widget _numberTile(
    String title,
    int value,
    List<int> options,
    ValueChanged<int> onChanged,
  ) {
    final opts = {...options, value}.toList()..sort();
    return ListTile(
      title: Text(title),
      trailing: DropdownButton<int>(
        value: value,
        onChanged: (v) => v == null ? null : onChanged(v),
        items: [
          for (final o in opts) DropdownMenuItem(value: o, child: Text('$o')),
        ],
      ),
    );
  }
}
