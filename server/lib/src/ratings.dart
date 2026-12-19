import 'package:matchmaker/matchmaker.dart';

import 'store.dart';

/// One rated player's change after a game.
class RatingChange {
  final String name;
  final int before;
  final int after;
  RatingChange(this.name, this.before, this.after);

  Map<String, Object?> toJson() => {
    'name': name,
    'before': before,
    'after': after,
  };
}

/// Updates skill ratings with TrueSkill (from the open-source `matchmaker`
/// package). TrueSkill handles one-on-one, free-for-all and partnership
/// games alike, so every game uses the same system.
class Ratings {
  final Store store;
  final TrueSkill trueSkill;

  Ratings(this.store, {TrueSkill? trueSkill})
    : trueSkill = trueSkill ?? const TrueSkill();

  /// Records a finished game. [names] has the claimed username for each
  /// seat, or null for guests and bots, who are left out. [placements] is
  /// 0 for first. [teams] groups partners. Needs two or more rated players
  /// (or teams) to count; returns the changes, empty if not rated.
  List<RatingChange> record(
    String game,
    List<String?> names,
    List<int> placements, {
    List<int>? teams,
  }) {
    // Group rated seats into teams (each player is their own team in
    // individual games).
    final groups = <int, List<int>>{};
    for (var i = 0; i < names.length; i++) {
      if (names[i] == null) continue;
      groups.putIfAbsent(teams?[i] ?? i, () => []).add(i);
    }
    if (groups.length < 2) return const [];
    final order = groups.keys.toList();
    final before = <int, SkillRecord>{
      for (final g in order)
        for (final s in groups[g]!) s: store.skill(game, names[s]!),
    };
    final shown = {for (final e in before.entries) e.key: e.value.display};
    final result = trueSkill.rate(
      [
        for (final g in order)
          [
            for (final s in groups[g]!)
              TrueSkillRating(mu: before[s]!.mu, sigma: before[s]!.sigma),
          ],
      ],
      ranks: [for (final g in order) placements[groups[g]!.first]],
    );
    final changes = <RatingChange>[];
    final now = DateTime.now();
    for (var t = 0; t < order.length; t++) {
      final seats = groups[order[t]]!;
      for (var k = 0; k < seats.length; k++) {
        final s = seats[k];
        final rec = before[s]!;
        rec
          ..mu = result[t][k].mu
          ..sigma = result[t][k].sigma
          ..games += 1
          ..wins += placements[s] == 0 ? 1 : 0
          ..lastPlayed = now;
        changes.add(RatingChange(names[s]!, shown[s]!, rec.display));
        // Accounts keep a rating history; plain names only the latest.
        store.addHistory(game, names[s]!, rec.display);
      }
    }
    store.changed();
    return changes;
  }
}
