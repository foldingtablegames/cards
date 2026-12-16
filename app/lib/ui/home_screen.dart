import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:gin_rummy/ui/new_game_screen.dart' as gin;
import 'package:material_ui/material_ui.dart' hide Card;

import '../services/profile.dart';
import '../session/online_session.dart';
import 'cards.dart';
import 'game_screen.dart';
import 'name_dialog.dart';
import 'room_screen.dart';
import 'solitaire_screen.dart';

class HomeScreen extends StatefulWidget {
  /// Table code from an invite link (`?room=CODE`).
  final String? inviteCode;
  const HomeScreen({super.key, this.inviteCode});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    final code = widget.inviteCode;
    if (code != null && code.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => joinByCode(context, code),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Folding Table'),
      actions: [
        IconButton(
          tooltip: 'About Folding Table',
          icon: const Icon(Icons.info_outline),
          onPressed: () => showAboutDialog(
            context: context,
            applicationName: 'Folding Table',
            applicationLegalese:
                'Free software under the GNU GPL v3 or later.\n'
                'Source code: github.com/silverXnoise/cardhouse\n\n'
                'Built with Flutter, Dart and many open-source packages. '
                'See CREDITS.md in the repository, or View licenses below. '
                'Thank you to their developers!',
          ),
        ),
        IconButton(
          tooltip: 'Join a table',
          icon: const Icon(Icons.login),
          onPressed: () => _askCode(context),
        ),
        ListenableBuilder(
          listenable: profile,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ActionChip(
              avatar: const Icon(Icons.person, size: 18),
              label: Text(profile.named ? profile.name! : 'Pick a username'),
              onPressed: () => showNameDialog(context),
            ),
          ),
        ),
      ],
    ),
    body: LayoutBuilder(
      builder: (context, box) => GridView.count(
        padding: const EdgeInsets.all(16),
        crossAxisCount: (box.maxWidth / 260).floor().clamp(1, 5),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.6,
        children: [
          for (final g in gameCatalog)
            if (g.listed) _GameTile(game: g),
        ],
      ),
    ),
  );

  Future<void> _askCode(BuildContext context) async {
    final ctl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Join a table'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(labelText: 'Table code'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctl.text),
            child: const Text('Join'),
          ),
        ],
      ),
    );
    if (code != null && code.trim().isNotEmpty && context.mounted) {
      joinByCode(context, code);
    }
  }
}

/// Joins a table by code. The game is learned from the server.
void joinByCode(BuildContext context, String code) {
  final session = OnlineSession.join(code);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final id = session.room?.game;
          final info = id == null
              ? null
              : gameCatalog.where((g) => g.id == id && g.listed).firstOrNull;
          return RoomScreen(
            session: session,
            game:
                info ??
                const GameInfo(
                  id: '',
                  name: 'Joining table',
                  blurb: '',
                  minPlayers: 1,
                  maxPlayers: 1,
                ),
          );
        },
      ),
    ),
  );
}

class _GameTile extends StatelessWidget {
  final GameInfo game;
  const _GameTile({required this.game});

  @override
  Widget build(BuildContext context) {
    final ready = game.status == GameStatus.playable;
    final theme = Theme.of(context);
    return Material(
      color: ready ? feltColor : Colors.grey.shade400,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: !ready
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => game.external
                      ? const gin.NewGameScreen()
                      : game.id == 'solitaire'
                      ? const SolitaireScreen()
                      : GameScreen(game: game),
                ),
              ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                game.name,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(
                  game.blurb,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
              Text(
                ready
                    ? (game.maxPlayers == 1
                          ? 'Solo'
                          : '${game.minPlayers == game.maxPlayers ? game.minPlayers : '${game.minPlayers}–${game.maxPlayers}'} players')
                    : 'Coming soon',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
