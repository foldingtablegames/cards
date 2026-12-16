import 'dart:convert';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart' hide Card;

import '../services/profile.dart';
import '../services/server.dart';

/// Top players for one game: skill ratings, or high scores for solo games.
class Leaderboard extends StatelessWidget {
  final GameInfo game;
  const Leaderboard({super.key, required this.game});

  Future<List<Map<String, dynamic>>> _load() async {
    final path = game.rating == RatingMode.highScore
        ? 'highscores/${game.id}'
        : 'leaderboard/${game.id}';
    final res = await http.get(ServerConfig.api(path));
    return (jsonDecode(res.body) as List).cast<Map<String, dynamic>>();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _load(),
    builder: (context, snap) {
      if (snap.hasError) {
        return const Center(
          child: Text("Couldn't reach the Folding Table server."),
        );
      }
      if (!snap.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final rows = snap.data!;
      if (rows.isEmpty) {
        return const Center(
          child: Text(
            'No rated games yet. Play a quick match to get on the board.',
          ),
        );
      }
      final high = game.rating == RatingMode.highScore;
      return ListView.separated(
        itemCount: rows.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final r = rows[i];
          final me = r['name'] == profile.name;
          return ListTile(
            leading: CircleAvatar(child: Text('${i + 1}')),
            title: Text(
              r['name'] as String,
              style: TextStyle(fontWeight: me ? FontWeight.bold : null),
            ),
            subtitle: high
                ? null
                : Text('${r['games']} games · ${r['wins']} wins'),
            trailing: Text(
              '${high ? r['score'] : r['rating']}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          );
        },
      );
    },
  );
}
