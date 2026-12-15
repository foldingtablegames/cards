/// Playing cards for Gin Rummy.
library;

enum Suit { clubs, diamonds, hearts, spades }

extension SuitSymbol on Suit {
  String get symbol => const ['♣', '♦', '♥', '♠'][index];
  String get letter => const ['C', 'D', 'H', 'S'][index];
  bool get isRed => this == Suit.diamonds || this == Suit.hearts;
}

/// A single card. [rank] is 1 (Ace) through 13 (King).
class Card implements Comparable<Card> {
  final int rank;
  final Suit suit;

  const Card(this.rank, this.suit) : assert(rank >= 1 && rank <= 13);

  /// Builds a card from its 0..51 id.
  factory Card.fromId(int id) => Card(id % 13 + 1, Suit.values[id ~/ 13]);

  /// Parses short notation such as `AS`, `10H`, `TD`, `QC`.
  factory Card.parse(String s) {
    final t = s.trim().toUpperCase();
    final suitChar = t[t.length - 1];
    final rankStr = t.substring(0, t.length - 1);
    final suit = Suit.values.firstWhere(
      (x) => x.letter == suitChar,
      orElse: () => throw FormatException('Bad suit in "$s"'),
    );
    const names = {'A': 1, 'T': 10, 'J': 11, 'Q': 12, 'K': 13};
    final rank = names[rankStr] ?? int.tryParse(rankStr);
    if (rank == null || rank < 1 || rank > 13) {
      throw FormatException('Bad rank in "$s"');
    }
    return Card(rank, suit);
  }

  /// Parses a space separated list of cards, e.g. `"AS 2S 3S KD"`.
  static List<Card> parseList(String s) => s
      .split(RegExp(r'\s+'))
      .where((x) => x.isNotEmpty)
      .map(Card.parse)
      .toList();

  /// Unique 0..51 id.
  int get id => suit.index * 13 + rank - 1;

  /// Deadwood value: Ace = 1, face cards = 10, others face value.
  int get value => rank > 10 ? 10 : rank;

  String get rankLabel => const [
    'A',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '10',
    'J',
    'Q',
    'K',
  ][rank - 1];

  /// Short code like `AS` or `10H`.
  String get code => '$rankLabel${suit.letter}';

  @override
  bool operator ==(Object other) =>
      other is Card && other.rank == rank && other.suit == suit;

  @override
  int get hashCode => id;

  /// Orders by rank, then suit.
  @override
  int compareTo(Card other) =>
      rank != other.rank ? rank - other.rank : suit.index - other.suit.index;

  @override
  String toString() => '$rankLabel${suit.symbol}';
}

/// A full 52-card deck in a fixed order.
List<Card> fullDeck() => List.generate(52, Card.fromId);
