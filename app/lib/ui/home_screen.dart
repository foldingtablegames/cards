import 'package:ftg_core/ftg_core.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:url_launcher/url_launcher.dart';

import 'dart:async';

import '../services/account_api.dart';
import '../services/presence.dart';
import '../services/profile.dart';
import '../session/online_session.dart';
import 'appearance_screen.dart';
import 'brand.dart';
import 'game_screen.dart';
import 'link_device.dart';
import 'name_dialog.dart';
import 'privacy.dart';
import 'room_screen.dart';
import 'solitaire_screen.dart';

class HomeScreen extends StatefulWidget {
  /// Table code from an invite link (`?room=CODE`).
  final String? inviteCode;

  /// Code from a scanned device-link QR code (`?link=CODE`).
  final String? linkCode;

  /// Ticket from an emailed sign-in link (`?signin=...`).
  final String? signInTicket;

  const HomeScreen({
    super.key,
    this.inviteCode,
    this.linkCode,
    this.signInTicket,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  StreamSubscription<Invite>? _invites;

  @override
  void initState() {
    super.initState();
    final code = widget.inviteCode;
    if (code != null && code.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => joinByCode(context, code),
      );
    }
    final link = widget.linkCode;
    if (link != null && link.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _linkHere(link));
    }
    final ticket = widget.signInTicket;
    if (ticket != null && ticket.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _emailSignIn(ticket));
    }
    _invites = presence.invites.stream.listen(_showInvite);
  }

  @override
  void dispose() {
    _invites?.cancel();
    super.dispose();
  }

  void _toast(String text, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text),
          action: action,
          duration: Duration(seconds: action == null ? 4 : 30),
        ),
      );

  void _showInvite(Invite i) {
    if (!mounted) return;
    _toast(
      '${i.from} invited you to ${i.game}',
      action: SnackBarAction(
        label: 'Join',
        onPressed: () => joinByCode(context, i.code),
      ),
    );
  }

  Future<void> _linkHere(String code) async {
    if (profile.named) {
      _toast('This device is already signed in as ${profile.name}.');
      return;
    }
    final ok = await showLinkThisDevice(context, code: code);
    if (ok == true && mounted) _toast('Signed in as ${profile.name}.');
  }

  Future<void> _emailSignIn(String ticket) async {
    try {
      await AccountApi.signInWithTicket(ticket);
      if (mounted) _toast('Signed in as ${profile.name}.');
    } on AccountError catch (e) {
      if (mounted) _toast(e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      titleSpacing: 20,
      // On phones the name is dropped and the username becomes an icon,
      // so the mark and the buttons never overlap.
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const FoldingTableMark(width: 34),
          if (!_compact(context)) ...[
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                'Folding Table',
                style: display(20),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'View source on GitHub',
          icon: const GithubMarkIcon(),
          onPressed: () => launchUrl(
            Uri.parse('https://github.com/foldingtablegames/cards'),
            mode: LaunchMode.externalApplication,
          ),
        ),
        IconButton(
          tooltip: 'About Folding Table',
          icon: const Icon(Icons.info_outline),
          onPressed: () => showAboutDialog(
            context: context,
            applicationName: 'Folding Table',
            applicationIcon: const FoldingTableMark(width: 48),
            applicationLegalese:
                'Free software under the GNU GPL v3 or later.\n\n'
                '$privacyPromise\n'
                'Privacy policy: foldingtable.games/privacy.html\n\n'
                'Rules: foldingtable.games  Docs: docs.foldingtable.cards\n'
                'Source code: github.com/foldingtablegames/cards\n\n'
                'Built with Flutter, Dart and many open-source packages. '
                'See CREDITS.md in the repository, or View licenses below. '
                'Thank you to their developers!',
          ),
        ),
        IconButton(
          tooltip: 'Cards and table',
          icon: const Icon(Icons.palette_outlined),
          onPressed: () => openAppearance(context),
        ),
        IconButton(
          tooltip: 'Join a table',
          icon: const Icon(Icons.login),
          onPressed: () => _askCode(context),
        ),
        ListenableBuilder(
          listenable: profile,
          builder: (context, _) => _compact(context)
              ? Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: IconButton(
                    tooltip: profile.named
                        ? 'Signed in as ${profile.name}'
                        : 'Pick a username',
                    icon: Icon(
                      profile.named ? Icons.person : Icons.person_outline,
                    ),
                    onPressed: () => showNameDialog(context),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.only(right: 12, left: 4),
                  child: ActionChip(
                    avatar: const Icon(Icons.person, size: 18),
                    label: Text(
                      profile.named ? profile.name! : 'Pick a username',
                    ),
                    onPressed: () => showNameDialog(context),
                  ),
                ),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, box) {
          final pad = box.maxWidth < 600 ? 20.0 : 40.0;
          final big = (box.maxWidth * 0.085).clamp(44.0, 104.0);
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pad, pad * 1.2, pad, pad),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(text: 'Pick a '),
                            TextSpan(
                              text: 'game',
                              style: display(big, color: BrandColors.tableRed),
                            ),
                            const TextSpan(text: '.'),
                          ],
                        ),
                        style: display(big).copyWith(height: 0.95),
                      ),
                      const SizedBox(height: 16),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: const Text(
                          'Play against the computer, or host a table and '
                          'share its code with friends. No account needed, no '
                          'downloads.',
                          style: TextStyle(
                            fontSize: 17,
                            height: 1.45,
                            color: BrandColors.graphite,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pad, 0, pad, pad * 1.5),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 320,
                    // Taller tiles when the system text size is larger, so
                    // the blurb keeps its three lines.
                    mainAxisExtent: MediaQuery.textScalerOf(context).scale(144),
                    crossAxisSpacing: 28,
                    mainAxisSpacing: 20,
                  ),
                  delegate: SliverChildListDelegate([
                    for (final g in gameCatalog)
                      if (g.listed) _GameTile(game: g),
                  ]),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pad, 0, pad, pad),
                sliver: SliverToBoxAdapter(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: const PrivacyNote(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  /// Phone-sized screens get a shorter app bar.
  static bool _compact(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 640;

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

class _GameTile extends StatefulWidget {
  final GameInfo game;
  const _GameTile({required this.game});

  @override
  State<_GameTile> createState() => _GameTileState();
}

class _GameTileState extends State<_GameTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final ready = game.status == GameStatus.playable;
    final players = !ready
        ? 'Coming soon'
        : game.maxPlayers == 1
        ? 'Solo'
        : '${game.minPlayers == game.maxPlayers ? game.minPlayers : '${game.minPlayers}–${game.maxPlayers}'} players';
    final rule = _hover && ready ? 3.0 : 1.0;
    return InkWell(
      onHover: (h) => setState(() => _hover = h),
      hoverColor: Colors.transparent,
      highlightColor: BrandColors.stone.withValues(alpha: 0.4),
      onTap: !ready
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => game.id == 'solitaire'
                    ? const SolitaireScreen()
                    : GameScreen(game: game),
              ),
            ),
      child: Container(
        // The rule thickens on hover; the padding shrinks by the same
        // amount so the text below it stays where it is.
        padding: EdgeInsets.only(top: 15 - rule),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: _hover && ready ? BrandColors.tableRed : BrandColors.ink,
              width: rule,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Long names (Texas Hold'em on a phone) shrink to fit the tile
            // instead of losing their ending.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                game.name,
                maxLines: 1,
                style: display(
                  26,
                  color: !ready
                      ? BrandColors.graphite
                      : _hover
                      ? BrandColors.ink
                      : BrandColors.tableRed,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Text(
                game.blurb,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: BrandColors.graphite,
                ),
              ),
            ),
            Text(
              players,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: BrandColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
