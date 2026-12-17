import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Card;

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
        );
      }
      return Scaffold(
        appBar: AppBar(title: Text(widget.game.name)),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: room == null ? _waiting(s) : _room(context, s, room),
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
