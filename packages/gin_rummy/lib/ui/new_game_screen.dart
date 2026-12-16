import 'dart:convert';

import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

import '../ai/computer_player.dart';
import '../engine/engine.dart';
import 'game_screen.dart';

const _prefsKey = 'newGameSettings';

/// Lets the player pick a difficulty and house rules, then starts a match.
class NewGameScreen extends StatefulWidget {
  const NewGameScreen({super.key});

  @override
  State<NewGameScreen> createState() => _NewGameScreenState();
}

class _NewGameScreenState extends State<NewGameScreen> {
  GameRules _rules = GameRules.standard;
  Difficulty _difficulty = Difficulty.easy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      setState(() {
        _rules = GameRules.fromJson(j['rules'] as Map<String, dynamic>);
        _difficulty = Difficulty.values.firstWhere(
          (d) => d.name == j['difficulty'],
          orElse: () => Difficulty.easy,
        );
      });
    } catch (_) {
      // Settings are a convenience; ignore anything unreadable.
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({'rules': _rules.toJson(), 'difficulty': _difficulty.name}),
      );
    } catch (_) {}
  }

  void _start() {
    _save();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(rules: _rules, difficulty: _difficulty),
      ),
    );
  }

  void _set(GameRules r) => setState(() => _rules = r);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = _rules;
    return Scaffold(
      appBar: AppBar(title: const Text('Gin Rummy')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('New game against the computer', style: text.titleLarge),
              const SizedBox(height: 16),
              Text('Difficulty', style: text.titleMedium),
              const SizedBox(height: 8),
              SegmentedButton<Difficulty>(
                segments: const [
                  ButtonSegment(value: Difficulty.easy, label: Text('Easy')),
                  ButtonSegment(value: Difficulty.hard, label: Text('Hard')),
                ],
                selected: {_difficulty},
                onSelectionChanged: (s) =>
                    setState(() => _difficulty = s.first),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('startGame'),
                onPressed: _start,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Start game'),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(child: Text('House rules', style: text.titleMedium)),
                  TextButton(
                    onPressed: r == GameRules.standard
                        ? null
                        : () => _set(GameRules.standard),
                    child: const Text('Reset to standard'),
                  ),
                ],
              ),
              _section('Knocking'),
              SwitchListTile(
                title: const Text('Straight Gin'),
                subtitle: const Text('No knocking. Only gin ends a hand.'),
                value: r.straightGin,
                onChanged: (v) => _set(
                  r.copyWith(straightGin: v, oklahoma: v ? false : null),
                ),
              ),
              SwitchListTile(
                title: const Text('Oklahoma Gin'),
                subtitle: const Text(
                  'The first upcard sets the knock limit (Ace means gin only). A spade upcard doubles the hand.',
                ),
                value: r.oklahoma,
                onChanged: (v) => _set(
                  r.copyWith(oklahoma: v, straightGin: v ? false : null),
                ),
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
                      : (v) => _set(r.copyWith(knockLimit: v.round())),
                ),
              ),
              _section('Melds'),
              SwitchListTile(
                title: const Text('Ace high in runs'),
                subtitle: const Text('Allow Q-K-A as well as A-2-3.'),
                value: r.aceHighRuns,
                onChanged: (v) => _set(r.copyWith(aceHighRuns: v)),
              ),
              SwitchListTile(
                title: const Text('Round the corner'),
                subtitle: const Text('Runs may wrap, like K-A-2.'),
                value: r.roundTheCorner,
                onChanged: (v) => _set(r.copyWith(roundTheCorner: v)),
              ),
              SwitchListTile(
                title: const Text('Lay-offs'),
                subtitle: const Text(
                  "Defender may add cards to the knocker's melds.",
                ),
                value: r.layoffsAllowed,
                onChanged: (v) => _set(r.copyWith(layoffsAllowed: v)),
              ),
              SwitchListTile(
                title: const Text("Can't discard your pickup"),
                subtitle: const Text(
                  'A card taken from the discard pile cannot be thrown back the same turn.',
                ),
                value: r.noImmediateDiscardOfPickup,
                onChanged: (v) =>
                    _set(r.copyWith(noImmediateDiscardOfPickup: v)),
              ),
              _section('Scoring'),
              _numberTile('Play to', r.targetScore, const [
                50,
                100,
                150,
                200,
                250,
              ], (v) => _set(r.copyWith(targetScore: v))),
              _numberTile('Gin bonus', r.ginBonus, const [
                10,
                20,
                25,
                30,
              ], (v) => _set(r.copyWith(ginBonus: v))),
              _numberTile('Undercut bonus', r.undercutBonus, const [
                10,
                20,
                25,
                30,
              ], (v) => _set(r.copyWith(undercutBonus: v))),
              SwitchListTile(
                title: const Text('Big Gin'),
                subtitle: Text(
                  'All 11 cards melded after drawing scores ${r.bigGinBonus} plus deadwood.',
                ),
                value: r.bigGinAllowed,
                onChanged: (v) => _set(r.copyWith(bigGinAllowed: v)),
              ),
              if (r.bigGinAllowed)
                _numberTile('Big Gin bonus', r.bigGinBonus, const [
                  31,
                  50,
                ], (v) => _set(r.copyWith(bigGinBonus: v))),
              _numberTile('Bonus per hand won', r.boxBonus, const [
                0,
                20,
                25,
              ], (v) => _set(r.copyWith(boxBonus: v))),
              _numberTile('Game bonus', r.gameBonus, const [
                0,
                100,
              ], (v) => _set(r.copyWith(gameBonus: v))),
              SwitchListTile(
                title: const Text('Shutout doubles'),
                subtitle: const Text(
                  "Double the winner's total if the loser scored nothing.",
                ),
                value: r.shutoutDoubles,
                onChanged: (v) => _set(r.copyWith(shutoutDoubles: v)),
              ),
              ListTile(
                title: const Text('Next dealer'),
                trailing: DropdownButton<DealerRotation>(
                  value: r.dealerRotation,
                  onChanged: (v) => _set(r.copyWith(dealerRotation: v)),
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
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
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
