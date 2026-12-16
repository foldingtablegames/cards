/// Meld detection, deadwood calculation and lay-offs.
library;

import 'card.dart';
import 'rules.dart';

enum MeldType { set, run }

/// A group of three or four cards of one rank, or a run of three or more
/// consecutive cards in one suit.
class Meld {
  final MeldType type;

  /// Cards in display order (runs are ordered low to high as played).
  final List<Card> cards;

  Meld(this.type, List<Card> cards) : cards = List.unmodifiable(cards);

  int get value => cards.fold(0, (s, c) => s + c.value);

  @override
  bool operator ==(Object other) =>
      other is Meld &&
      other.type == type &&
      other.cards.toSet().containsAll(cards) &&
      other.cards.length == cards.length;

  @override
  int get hashCode => Object.hashAllUnordered(cards);

  @override
  String toString() => '${type.name}(${cards.join(' ')})';
}

/// True if [cards] form a valid set (3 or 4 cards of one rank).
bool isValidSet(List<Card> cards) =>
    cards.length >= 3 &&
    cards.length <= 4 &&
    cards.every((c) => c.rank == cards.first.rank) &&
    cards.map((c) => c.suit).toSet().length == cards.length;

/// Rank sequences a run may follow under [rules]. Each sequence lists ranks
/// in order; any 3+ consecutive slice of one sequence is a valid run.
List<List<int>> _runSequences(GameRules rules) {
  if (rules.roundTheCorner) {
    // Every rotation of A..K is a valid ordering; slices wrap.
    return [
      for (var s = 1; s <= 13; s++)
        [for (var i = 0; i < 13; i++) (s - 1 + i) % 13 + 1],
    ];
  }
  if (rules.aceHighRuns) {
    return [
      [for (var r = 1; r <= 13; r++) r, 1],
    ];
  }
  return [
    [for (var r = 1; r <= 13; r++) r],
  ];
}

/// Orders the cards of a run for display, or returns null if they are not a
/// valid run under [rules].
List<Card>? orderRun(List<Card> cards, GameRules rules) {
  if (cards.length < 3 || cards.length > 13) return null;
  final suit = cards.first.suit;
  if (cards.any((c) => c.suit != suit)) return null;
  final ranks = cards.map((c) => c.rank).toSet();
  if (ranks.length != cards.length) return null;
  for (final seq in _runSequences(rules)) {
    for (var start = 0; start + cards.length <= seq.length; start++) {
      final slice = seq.sublist(start, start + cards.length);
      if (slice.toSet().length == slice.length &&
          slice.toSet().containsAll(ranks)) {
        return [for (final r in slice) Card(r, suit)];
      }
    }
  }
  return null;
}

bool isValidRun(List<Card> cards, GameRules rules) =>
    orderRun(cards, rules) != null;

/// Every set and run that can be made from [hand].
List<Meld> allPossibleMelds(List<Card> hand, GameRules rules) {
  final melds = <Meld>[];
  final byRank = <int, List<Card>>{};
  final bySuit = <Suit, Set<int>>{};
  for (final c in hand) {
    byRank.putIfAbsent(c.rank, () => []).add(c);
    bySuit.putIfAbsent(c.suit, () => {}).add(c.rank);
  }
  // Sets of 3 and 4.
  for (final group in byRank.values) {
    if (group.length < 3) continue;
    if (group.length == 4) melds.add(Meld(MeldType.set, group));
    for (var skip = 0; skip < group.length; skip++) {
      if (group.length == 3 && skip > 0) break;
      final s = group.length == 3
          ? group
          : [
              for (var i = 0; i < 4; i++)
                if (i != skip) group[i],
            ];
      melds.add(Meld(MeldType.set, s));
    }
  }
  // Runs.
  final seen = <String>{};
  for (final entry in bySuit.entries) {
    final suit = entry.key;
    final have = entry.value;
    if (have.length < 3) continue;
    for (final seq in _runSequences(rules)) {
      for (var start = 0; start < seq.length; start++) {
        final ranks = <int>[];
        for (var i = start; i < seq.length; i++) {
          final r = seq[i];
          if (!have.contains(r) || ranks.contains(r)) break;
          ranks.add(r);
          if (ranks.length >= 3) {
            final key = '${suit.index}:${(ranks.toList()..sort()).join(',')}';
            if (seen.add(key)) {
              melds.add(
                Meld(MeldType.run, [for (final x in ranks) Card(x, suit)]),
              );
            }
          }
        }
      }
    }
  }
  return melds;
}

/// The best way to meld a hand: the arrangement with the least deadwood.
class HandAnalysis {
  final List<Meld> melds;
  final List<Card> deadwood;

  HandAnalysis(List<Meld> melds, List<Card> deadwood)
    : melds = List.unmodifiable(melds),
      deadwood = List.unmodifiable(deadwood..sort());

  int get deadwoodValue => deadwood.fold(0, (s, c) => s + c.value);

  bool get isGin => deadwood.isEmpty;

  @override
  String toString() => 'melds: $melds, deadwood: $deadwood ($deadwoodValue)';
}

/// Finds the meld arrangement of [hand] with the lowest deadwood value.
/// Ties are broken in favour of fewer deadwood cards.
HandAnalysis analyzeHand(List<Card> hand, GameRules rules) {
  final cards = List<Card>.of(hand);
  final n = cards.length;
  final index = {for (var i = 0; i < n; i++) cards[i]: i};
  final melds = allPossibleMelds(cards, rules);
  final masks = [
    for (final m in melds) m.cards.fold<int>(0, (a, c) => a | (1 << index[c]!)),
  ];
  final byCard = List.generate(n, (_) => <int>[]);
  for (var m = 0; m < melds.length; m++) {
    for (final c in melds[m].cards) {
      byCard[index[c]!].add(m);
    }
  }

  var bestValue = -1;
  var bestCount = -1;
  var bestChoice = <int>[];
  final chosen = <int>[];

  void search(int used, int meldedValue, int meldedCount) {
    var i = 0;
    while (i < n && (used & (1 << i)) != 0) {
      i++;
    }
    if (i == n) {
      if (meldedValue > bestValue ||
          (meldedValue == bestValue && meldedCount > bestCount)) {
        bestValue = meldedValue;
        bestCount = meldedCount;
        bestChoice = List.of(chosen);
      }
      return;
    }
    for (final m in byCard[i]) {
      if (masks[m] & used != 0) continue;
      chosen.add(m);
      search(
        used | masks[m],
        meldedValue + melds[m].value,
        meldedCount + melds[m].cards.length,
      );
      chosen.removeLast();
    }
    // Card i stays as deadwood.
    search(used | (1 << i), meldedValue, meldedCount);
  }

  search(0, 0, 0);
  final picked = [for (final m in bestChoice) melds[m]];
  final inMeld = {for (final m in picked) ...m.cards};
  return HandAnalysis(picked, [
    for (final c in cards)
      if (!inMeld.contains(c)) c,
  ]);
}

/// Deadwood value of the best arrangement of [hand].
int deadwoodValue(List<Card> hand, GameRules rules) =>
    analyzeHand(hand, rules).deadwoodValue;

/// A card the defender adds to one of the knocker's melds.
class Layoff {
  final Card card;

  /// Index into the knocker's meld list.
  final int meldIndex;

  const Layoff(this.card, this.meldIndex);

  @override
  String toString() => '$card -> meld $meldIndex';
}

/// The defender's result after melding and laying off.
class DefenderResult {
  final HandAnalysis analysis;
  final List<Layoff> layoffs;

  /// The knocker's melds with laid-off cards added.
  final List<Meld> extendedKnockerMelds;

  DefenderResult(this.analysis, this.layoffs, this.extendedKnockerMelds);

  int get deadwoodValue => analysis.deadwoodValue;
}

/// Works out the defender's best result: the combination of own melds and
/// lay-offs onto [knockerMelds] that leaves the least deadwood.
DefenderResult resolveDefender(
  List<Card> defenderHand,
  List<Meld> knockerMelds,
  GameRules rules, {
  bool allowLayoffs = true,
}) {
  final base = analyzeHand(defenderHand, rules);
  if (!allowLayoffs || knockerMelds.isEmpty) {
    return DefenderResult(base, const [], knockerMelds);
  }
  // Only cards matching a set's rank or a run's suit can ever be laid off.
  final candidates = defenderHand
      .where(
        (c) => knockerMelds.any(
          (m) => m.type == MeldType.set
              ? m.cards.first.rank == c.rank && m.cards.length < 4
              : m.cards.first.suit == c.suit,
        ),
      )
      .toList();

  var best = DefenderResult(base, const [], knockerMelds);
  final total = 1 << candidates.length;
  for (var mask = 1; mask < total; mask++) {
    final subset = [
      for (var i = 0; i < candidates.length; i++)
        if (mask & (1 << i) != 0) candidates[i],
    ];
    final assignment = _assignLayoffs(subset, knockerMelds, rules);
    if (assignment == null) continue;
    final rest = defenderHand.where((c) => !subset.contains(c)).toList();
    final analysis = analyzeHand(rest, rules);
    if (analysis.deadwoodValue < best.deadwoodValue ||
        (analysis.deadwoodValue == best.deadwoodValue &&
            analysis.deadwood.length < best.analysis.deadwood.length)) {
      best = DefenderResult(analysis, assignment.$1, assignment.$2);
    }
  }
  return best;
}

/// Tries to place every card of [cards] on [melds] so each meld stays valid.
(List<Layoff>, List<Meld>)? _assignLayoffs(
  List<Card> cards,
  List<Meld> melds,
  GameRules rules,
) {
  final added = List.generate(melds.length, (_) => <Card>[]);

  bool valid(int m) {
    final all = [...melds[m].cards, ...added[m]];
    return melds[m].type == MeldType.set
        ? isValidSet(all)
        : isValidRun(all, rules);
  }

  bool place(int i) {
    if (i == cards.length) {
      for (var m = 0; m < melds.length; m++) {
        if (added[m].isNotEmpty && !valid(m)) return false;
      }
      return true;
    }
    final c = cards[i];
    for (var m = 0; m < melds.length; m++) {
      final meld = melds[m];
      final fits = meld.type == MeldType.set
          ? meld.cards.first.rank == c.rank
          : meld.cards.first.suit == c.suit;
      if (!fits) continue;
      added[m].add(c);
      if (place(i + 1)) return true;
      added[m].removeLast();
    }
    return false;
  }

  if (!place(0)) return null;
  final layoffs = <Layoff>[];
  final extended = <Meld>[];
  for (var m = 0; m < melds.length; m++) {
    for (final c in added[m]) {
      layoffs.add(Layoff(c, m));
    }
    final all = [...melds[m].cards, ...added[m]];
    extended.add(
      added[m].isEmpty
          ? melds[m]
          : Meld(
              melds[m].type,
              melds[m].type == MeldType.run ? orderRun(all, rules)! : all,
            ),
    );
  }
  return (layoffs, extended);
}
