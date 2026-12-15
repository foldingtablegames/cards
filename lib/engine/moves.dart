/// Moves a player can make, as values. Used by computer players now and
/// for sending moves over the network later.
library;

import 'card.dart';
import 'hand.dart';

sealed class Move {
  const Move();

  /// Applies this move for [player] to [hand].
  void applyTo(GinHand hand, int player);

  Map<String, Object> toJson();

  factory Move.fromJson(Map<String, dynamic> j) {
    Card card() => Card.parse(j['card'] as String);
    return switch (j['type']) {
      'takeUpcard' => const TakeUpcard(),
      'passUpcard' => const PassUpcard(),
      'drawStock' => const DrawStock(),
      'drawDiscard' => const DrawDiscard(),
      'discard' => Discard(card()),
      'knock' => Knock(card()),
      'bigGin' => const DeclareBigGin(),
      _ => throw FormatException('Unknown move ${j['type']}'),
    };
  }
}

class TakeUpcard extends Move {
  const TakeUpcard();
  @override
  void applyTo(GinHand hand, int player) => hand.takeUpcard(player);
  @override
  Map<String, Object> toJson() => {'type': 'takeUpcard'};
  @override
  String toString() => 'TakeUpcard';
}

class PassUpcard extends Move {
  const PassUpcard();
  @override
  void applyTo(GinHand hand, int player) => hand.passUpcard(player);
  @override
  Map<String, Object> toJson() => {'type': 'passUpcard'};
  @override
  String toString() => 'PassUpcard';
}

class DrawStock extends Move {
  const DrawStock();
  @override
  void applyTo(GinHand hand, int player) => hand.drawFromStock(player);
  @override
  Map<String, Object> toJson() => {'type': 'drawStock'};
  @override
  String toString() => 'DrawStock';
}

class DrawDiscard extends Move {
  const DrawDiscard();
  @override
  void applyTo(GinHand hand, int player) => hand.drawFromDiscard(player);
  @override
  Map<String, Object> toJson() => {'type': 'drawDiscard'};
  @override
  String toString() => 'DrawDiscard';
}

class Discard extends Move {
  final Card card;
  const Discard(this.card);
  @override
  void applyTo(GinHand hand, int player) => hand.discard(player, card);
  @override
  Map<String, Object> toJson() => {'type': 'discard', 'card': card.code};
  @override
  String toString() => 'Discard($card)';
}

class Knock extends Move {
  final Card card;
  const Knock(this.card);
  @override
  void applyTo(GinHand hand, int player) => hand.knock(player, card);
  @override
  Map<String, Object> toJson() => {'type': 'knock', 'card': card.code};
  @override
  String toString() => 'Knock($card)';
}

class DeclareBigGin extends Move {
  const DeclareBigGin();
  @override
  void applyTo(GinHand hand, int player) => hand.declareBigGin(player);
  @override
  Map<String, Object> toJson() => {'type': 'bigGin'};
  @override
  String toString() => 'DeclareBigGin';
}
