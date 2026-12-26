import 'package:ftg_core/ftg_core.dart' hide Card;
import 'package:ftg_games/ftg_games.dart';
import 'package:material_ui/material_ui.dart';

import '../services/profile.dart';
import '../session/local_session.dart';
import 'guide_links.dart';
import 'leaderboard.dart';
import 'table_screen.dart';

/// Pick a Solitaire game, or see its high scores.
class SolitaireScreen extends StatefulWidget {
  const SolitaireScreen({super.key});

  @override
  State<SolitaireScreen> createState() => _SolitaireScreenState();
}

class _SolitaireScreenState extends State<SolitaireScreen> {
  GameInfo _board = solitaireVariants.first;

  void _play(GameInfo g) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TableScreen(
        title: g.name,
        game: g,
        session: LocalSession(
          gameRegistry[g.id]!,
          players: 1,
          level: BotLevel.normal,
          playerName: profile.displayName,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Solitaire'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Play'),
            Tab(text: 'High scores'),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: TabBarView(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final g in solitaireVariants)
                      Card(
                        child: ListTile(
                          title: Text(g.name),
                          subtitle: Text(g.blurb),
                          trailing: const Icon(Icons.play_arrow),
                          onTap: () => _play(g),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      'Tap a card to send it to the best spot, or drag it where you want it. '
                      'Winning scores go on the high-score table if you have a username.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    // The Solitaire rules on the website, in a new tab (#82).
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const ValueKey('howToPlay'),
                        icon: const Icon(Icons.menu_book_outlined),
                        label: const Text('How to play Solitaire'),
                        onPressed: () => openGuide(gameInfo('solitaire')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: DropdownButton<GameInfo>(
                    value: _board,
                    items: [
                      for (final g in solitaireVariants)
                        DropdownMenuItem(value: g, child: Text(g.name)),
                    ],
                    onChanged: (g) => setState(() => _board = g!),
                  ),
                ),
                Expanded(
                  child: Leaderboard(key: ValueKey(_board.id), game: _board),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
