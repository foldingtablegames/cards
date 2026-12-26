import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:gin_rummy/engine/rules.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import '../services/build_info.dart';
import '../services/play_styles.dart';
import '../services/profile.dart';
import '../services/server.dart';
import '../session/local_session.dart';
import '../session/online_session.dart';
import 'blackjack_house_rules.dart';
import 'gin_house_rules.dart';
import 'guide_links.dart';
import 'leaderboard.dart';
import 'name_dialog.dart';
import 'play_style_editor.dart';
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

  /// Gin Rummy's house rules, loaded from last time.
  GameRules? _ginRules;

  /// Blackjack's house rules (decks and shuffling, #49), as options;
  /// empty for standard rules.
  Map<String, Object?> _blackjackRules = const {};

  /// Poker computer players' styles: the server's, and any seats tweaked in
  /// the development-only editor (#96).
  PlayStyleBook _styleBook = PlayStyleBook.builtIn;
  Map<int, PlayStyle> _styleOverrides = {};

  /// Styles for a game against the computer, or null for other games.
  SeatStyles? get _styles => _def.usesPlayStyles
      ? SeatStyles(_styleBook, {
          for (final e in _styleOverrides.entries)
            if (e.key < _players) e.key: e.value,
        })
      : null;

  GameDefinition get _def => gameRegistry[widget.game.id]!;

  bool get _isGin => widget.game.id == 'gin-rummy';
  bool get _isBlackjack => widget.game.id == 'blackjack';

  /// Games with house rules on this page.
  bool get _hasHouseRules => _isGin || _isBlackjack;

  /// House rules to play with, or null for standard rules.
  Map<String, Object?>? get _options {
    if (_isBlackjack) return _blackjackRules.isEmpty ? null : _blackjackRules;
    final r = _ginRules;
    if (!_isGin || r == null || r == GameRules.standard) return null;
    return r.toJson();
  }

  @override
  void initState() {
    super.initState();
    if (_isGin) {
      loadGinRules().then((r) {
        if (mounted) setState(() => _ginRules = r);
      });
    }
    if (_isBlackjack) {
      loadBlackjackRules().then((r) {
        if (mounted) setState(() => _blackjackRules = r);
      });
    }
    if (_def.usesPlayStyles) {
      PlayStyles.load().then((b) {
        if (mounted) setState(() => _styleBook = b);
      });
    }
  }

  void _setGinRules(GameRules r) {
    setState(() => _ginRules = r);
    saveGinRules(r);
  }

  void _setBlackjackRules(Map<String, Object?> o) {
    setState(() => _blackjackRules = o);
    saveBlackjackRules(o);
  }

  Widget _houseRules(BuildContext context) {
    final r = _ginRules ?? GameRules.standard;
    final changed = _isBlackjack
        ? Blackjack.describeOptions(_blackjackRules)
        : describeHouseRules(r);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: ExpansionTile(
        key: const Key('houseRules'),
        tilePadding: EdgeInsets.zero,
        title: const Text('House rules'),
        subtitle: Text(
          changed.isEmpty ? 'Standard rules' : changed.join(', '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        children: [
          if (_isBlackjack)
            BlackjackHouseRules(
              options: _blackjackRules,
              onChanged: _setBlackjackRules,
            )
          else
            GinHouseRules(rules: r, onChanged: _setGinRules),
        ],
      ),
    );
  }

  Widget _playStyles(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: ExpansionTile(
      key: const Key('playStyles'),
      tilePadding: EdgeInsets.zero,
      title: const Text('Computer play styles'),
      subtitle: Text(
        _styleOverrides.keys.any((s) => s < _players)
            ? 'Changed for this game'
            : 'Development builds only',
      ),
      children: [
        PlayStyleEditor(
          book: _styleBook,
          seats: [
            for (var i = 1; i < _players; i++)
              (i, LocalSession.botNames[i - 1]),
          ],
          overrides: _styleOverrides,
          onChanged: (o) => setState(() => _styleOverrides = o),
        ),
      ],
    ),
  );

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
                    const SizedBox(height: 8),
                    // The game's rules on the website, in a new tab (#82).
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const ValueKey('howToPlay'),
                        icon: const Icon(Icons.menu_book_outlined),
                        label: Text('How to play ${g.name}'),
                        onPressed: () => openGuide(g),
                      ),
                    ),
                    const SizedBox(height: 8),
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
                    if (_hasHouseRules) _houseRules(context),
                    if (_def.usesPlayStyles && BuildInfo.isPreRelease)
                      _playStyles(context),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      icon: const Icon(Icons.smart_toy_outlined),
                      label: const Text('Play against the computer'),
                      onPressed: () => _open(
                        TableScreen(
                          title: g.name,
                          game: g,
                          session: LocalSession(
                            _def,
                            players: _players,
                            level: _level,
                            playerName: profile.displayName,
                            options: _options,
                            styles: _styles,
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
                                session: OnlineSession.host(
                                  g.id,
                                  _players,
                                  options: _options,
                                ),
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
                      'Quick matches pair you with players near your skill and count toward your rating.'
                      '${_hasHouseRules ? ' Your house rules apply to games against the computer and tables you host; quick matches use standard rules.' : ''}',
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
