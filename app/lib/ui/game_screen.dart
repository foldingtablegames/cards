import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import '../services/profile.dart';
import '../services/server.dart';
import '../session/local_session.dart';
import '../session/online_session.dart';
import 'leaderboard.dart';
import 'name_dialog.dart';
import 'room_screen.dart';
import 'table_screen.dart';

/// One game's page: play the computer, host or join a table, quick match,
/// and the leaderboard.
class GameScreen extends StatefulWidget {
  final GameInfo game;
  const GameScreen({super.key, required this.game});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late int _players = widget.game.defaultPlayers;
  BotLevel _level = BotLevel.normal;

  GameDefinition get _def => gameRegistry[widget.game.id]!;

  void _open(Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(g.name),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Play'),
              Tab(text: 'Leaderboard'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      g.blurb,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    if (g.minPlayers != g.maxPlayers) ...[
                      Text('Players: $_players'),
                      Slider(
                        value: _players.toDouble(),
                        min: g.minPlayers.toDouble(),
                        max: g.maxPlayers.toDouble(),
                        divisions: g.maxPlayers - g.minPlayers,
                        label: '$_players',
                        onChanged: (v) => setState(() => _players = v.round()),
                      ),
                    ],
                    const Text('Computer players'),
                    const SizedBox(height: 6),
                    SegmentedButton<BotLevel>(
                      segments: const [
                        ButtonSegment(
                          value: BotLevel.easy,
                          label: Text('Easy'),
                        ),
                        ButtonSegment(
                          value: BotLevel.normal,
                          label: Text('Normal'),
                        ),
                        ButtonSegment(
                          value: BotLevel.hard,
                          label: Text('Hard'),
                        ),
                      ],
                      selected: {_level},
                      onSelectionChanged: (s) =>
                          setState(() => _level = s.first),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      icon: const Icon(Icons.smart_toy_outlined),
                      label: const Text('Play against the computer'),
                      onPressed: () => _open(
                        TableScreen(
                          title: g.name,
                          session: LocalSession(
                            _def,
                            players: _players,
                            level: _level,
                            playerName: profile.displayName,
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 40),
                    Text(
                      'Online',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (!ServerConfig.onlineAvailable)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Online play is not set up on this site yet.',
                        ),
                      ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.group_add_outlined),
                      label: Text('Host a table for $_players'),
                      onPressed: !ServerConfig.onlineAvailable
                          ? null
                          : () => _open(
                              RoomScreen(
                                game: g,
                                session: OnlineSession.host(g.id, _players),
                              ),
                            ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.bolt),
                      label: Text('Quick match ($_players players, rated)'),
                      onPressed: !ServerConfig.onlineAvailable
                          ? null
                          : () async {
                              if (!profile.named) await showNameDialog(context);
                              if (!context.mounted) return;
                              _open(
                                RoomScreen(
                                  game: g,
                                  session: OnlineSession.quickMatch(
                                    g.id,
                                    _players,
                                  ),
                                ),
                              );
                            },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Hosting gives you a code and link to share. Seats nobody takes are filled with computer players. '
                      'Quick matches pair you with players near your skill and count toward your rating.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            Leaderboard(game: g),
          ],
        ),
      ),
    );
  }
}
