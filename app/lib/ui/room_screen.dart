import 'package:flutter/services.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import '../services/account_api.dart';
import '../services/profile.dart';
import '../session/online_session.dart';
import 'table_screen.dart';

/// Waiting room for an online table: share the code or link, wait for
/// friends, then the host starts. Empty seats are filled with computer
/// players. Also shows quick-match progress.
class RoomScreen extends StatefulWidget {
  final OnlineSession session;
  final GameInfo game;
  const RoomScreen({super.key, required this.session, required this.game});

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  @override
  void dispose() {
    widget.session.dispose();
    super.dispose();
  }

  String _link(String code) => Uri.base
      .replace(queryParameters: {'room': code}, fragment: '')
      .toString();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (context, _) {
      final s = widget.session;
      final room = s.room;
      if (room != null && room.started && s.view != null) {
        return TableScreen(
          session: s,
          title: '${widget.game.name} · ${room.code}',
          ownsSession: false,
          game: widget.game,
        );
      }
      return Scaffold(
        appBar: AppBar(title: Text(widget.game.name)),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: room == null ? _waiting(s) : _room(context, s, room),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _waiting(OnlineSession s) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (s.error == null) const CircularProgressIndicator(),
      const SizedBox(height: 16),
      Text(
        s.error ??
            (s.queued
                ? 'Finding opponents near your skill level…'
                : 'Connecting…'),
        textAlign: TextAlign.center,
      ),
    ],
  );

  /// The host's house rules in a few words, or null for standard rules.
  List<String>? _houseRules(RoomState room) {
    final o = room.options;
    final describe = gameRegistry[room.game]?.describeOptions;
    if (o == null || describe == null) return null;
    try {
      return describe(o);
    } catch (_) {
      return null;
    }
  }

  /// Account holders can send the table code to online friends.
  Future<void> _inviteFriend(BuildContext context, OnlineSession s) async {
    List<Map> online;
    try {
      final summary = await AccountApi.summary();
      online = [
        for (final f in (summary['friends'] as List? ?? const []).cast<Map>())
          if (f['online'] == true) f,
      ];
    } on AccountError catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    }
    if (!context.mounted) return;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Invite a friend'),
        children: [
          if (online.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Text(
                'None of your friends are online. Share the invite link '
                'instead.',
              ),
            ),
          for (final f in online)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, f['name'] as String),
              child: Text(f['name'] as String),
            ),
        ],
      ),
    );
    if (name != null) s.invite(name);
  }

  Widget _room(BuildContext context, OnlineSession s, RoomState room) {
    final open = room.seats.where((x) => x.name == null).length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Table code',
          style: Theme.of(context).textTheme.labelLarge,
          textAlign: TextAlign.center,
        ),
        SelectableText(
          room.code,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.displayMedium,
        ),
        TextButton.icon(
          icon: const Icon(Icons.link),
          label: const Text('Copy invite link'),
          onPressed: () =>
              Clipboard.setData(ClipboardData(text: _link(room.code))),
        ),
        if (profile.account && !room.started)
          TextButton.icon(
            icon: const Icon(Icons.people_outline),
            label: const Text('Invite a friend'),
            onPressed: () => _inviteFriend(context, s),
          ),
        const SizedBox(height: 12),
        for (var i = 0; i < room.seats.length; i++)
          ListTile(
            leading: Icon(
              room.seats[i].name == null
                  ? Icons.event_seat_outlined
                  : Icons.person,
            ),
            title: Text(room.seats[i].name ?? 'Open seat'),
            subtitle: i == room.you ? const Text('You') : null,
          ),
        if (room.rated) const Text('Rated game', textAlign: TextAlign.center),
        if (_houseRules(room) case final rules? when rules.isNotEmpty)
          Text(
            'House rules: ${rules.join(', ')}.',
            textAlign: TextAlign.center,
          ),
        if (s.notice != null && s.error == null)
          Text(s.notice!, textAlign: TextAlign.center),
        if (s.error != null)
          Text(
            s.error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 16),
        if (room.host)
          FilledButton(
            onPressed: s.start,
            child: Text(
              open == 0
                  ? 'Start game'
                  : 'Start ($open computer player${open == 1 ? '' : 's'})',
            ),
          )
        else
          const Text(
            'Waiting for the host to start…',
            textAlign: TextAlign.center,
          ),
      ],
    );
  }
}
