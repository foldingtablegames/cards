import 'dart:math';

/// The four suits, in the same order Gin Rummy uses.
enum Suit { clubs, diamonds, hearts, spades }

extension SuitInfo on Suit {
  String get symbol => const ['♣', '♦', '♥', '♠'][index];
  String get letter => const ['C', 'D', 'H', 'S'][index];
  bool get isRed => this == Suit.diamonds || this == Suit.hearts;
  String get plural => name;

  static Suit fromLetter(String l) => Suit.values.firstWhere(
    (s) => s.letter == l.toUpperCase(),
    orElse: () => throw FormatException('Bad suit "$l"'),
  );
}

/// A card from a standard 52-card deck. [rank] is 1 (Ace) to 13 (King).
///
/// The encoding (ids 0..51 and codes like `AS`, `10H`) matches Gin Rummy's
/// engine so the two can share views and assets.
class Card implements Comparable<Card> {
  final int rank;
  final Suit suit;

  const Card(this.rank, this.suit) : assert(rank >= 1 && rank <= 13);

  factory Card.fromId(int id) => Card(id % 13 + 1, Suit.values[id ~/ 13]);

  /// Parses `AS`, `10H`, `TD`, `QC`.
  factory Card.parse(String s) {
    final t = s.trim().toUpperCase();
    if (t.length < 2) throw FormatException('Bad card "$s"');
    final suit = SuitInfo.fromLetter(t[t.length - 1]);
    final rank = parseRank(t.substring(0, t.length - 1));
    return Card(rank, suit);
  }

  static int parseRank(String r) {
    const names = {'A': 1, 'T': 10, 'J': 11, 'Q': 12, 'K': 13};
    final rank = names[r.toUpperCase()] ?? int.tryParse(r);
    if (rank == null || rank < 1 || rank > 13) {
      throw FormatException('Bad rank "$r"');
    }
    return rank;
  }

  static List<Card> parseList(String s) => s
      .split(RegExp(r'\s+'))
      .where((x) => x.isNotEmpty)
      .map(Card.parse)
      .toList();

  int get id => suit.index * 13 + rank - 1;

  /// Rank with Ace high: 2..14.
  int get aceHigh => rank == 1 ? 14 : rank;

  static String rankName(int rank) => const [
    'A', '2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', //
  ][rank - 1];

  static String rankWord(int rank, {bool plural = false}) {
    const words = [
      'Ace', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', //
      'Nine', 'Ten', 'Jack', 'Queen', 'King',
    ];
    final w = words[rank - 1];
    return plural ? (rank == 6 ? 'Sixes' : '${w}s') : w;
  }

  String get rankLabel => rankName(rank);
  String get code => '$rankLabel${suit.letter}';
  String get label => '$rankLabel${suit.symbol}';

  @override
  bool operator ==(Object other) =>
      other is Card && other.rank == rank && other.suit == suit;

  @override
  int get hashCode => id;

  @override
  int compareTo(Card other) =>
      rank != other.rank ? rank - other.rank : suit.index - other.suit.index;

  @override
  String toString() => label;
}

/// A fresh 52-card deck in a fixed order.
List<Card> fullDeck() => List.generate(52, Card.fromId);

/// A shuffled 52-card deck.
List<Card> shuffledDeck(Random rng) => fullDeck()..shuffle(rng);

/// Sorts a hand by suit then rank, the way most trick games are held.
List<Card> sortBySuit(Iterable<Card> cards, {bool aceHigh = true}) {
  final l = cards.toList();
  l.sort((a, b) {
    if (a.suit != b.suit) return a.suit.index - b.suit.index;
    return aceHigh ? a.aceHigh - b.aceHigh : a.rank - b.rank;
  });
  return l;
}

/// Sorts a hand by rank then suit.
List<Card> sortByRank(Iterable<Card> cards, {bool aceHigh = false}) {
  final l = cards.toList();
  l.sort((a, b) {
    final ra = aceHigh ? a.aceHigh : a.rank, rb = aceHigh ? b.aceHigh : b.rank;
    return ra != rb ? ra - rb : a.suit.index - b.suit.index;
  });
  return l;
}
