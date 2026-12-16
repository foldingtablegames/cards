import 'package:material_ui/material_ui.dart' hide Card;

import '../engine/engine.dart';

const cardAspect = 0.7; // width / height

/// A face-up playing card.
class PlayingCard extends StatelessWidget {
  final Card card;
  final double width;
  final bool selected;
  final bool highlighted;
  final Color? meldColor;

  const PlayingCard({
    super.key,
    required this.card,
    required this.width,
    this.selected = false,
    this.highlighted = false,
    this.meldColor,
  });

  @override
  Widget build(BuildContext context) {
    final h = width / cardAspect;
    final color = card.suit.isRed
        ? const Color(0xFFC62828)
        : const Color(0xFF1B1B1B);
    final corner = TextStyle(
      color: color,
      fontSize: width * 0.26,
      fontWeight: FontWeight.w700,
      height: 1,
    );
    return Semantics(
      label: '${card.rankLabel} of ${card.suit.name}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: width,
        height: h,
        decoration: BoxDecoration(
          color: highlighted ? const Color(0xFFFFF8E1) : Colors.white,
          borderRadius: BorderRadius.circular(width * 0.1),
          border: Border.all(
            color: selected
                ? const Color(0xFF1565C0)
                : meldColor ?? Colors.black26,
            width: selected ? 3 : (meldColor != null ? 2.5 : 1),
          ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 3,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              left: width * 0.07,
              top: width * 0.06,
              child: Column(
                children: [
                  Text(card.rankLabel, style: corner),
                  Text(
                    card.suit.symbol,
                    style: corner.copyWith(fontSize: width * 0.22),
                  ),
                ],
              ),
            ),
            Center(
              child: Padding(
                padding: EdgeInsets.only(top: width * 0.25, left: width * 0.2),
                child: Text(
                  card.suit.symbol,
                  style: TextStyle(
                    color: color,
                    fontSize: width * 0.5,
                    height: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The back of a card.
class CardBack extends StatelessWidget {
  final double width;
  final String? label;

  const CardBack({super.key, required this.width, this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: width / cardAspect,
      decoration: BoxDecoration(
        color: const Color(0xFF1A3A6B),
        borderRadius: BorderRadius.circular(width * 0.1),
        border: Border.all(color: Colors.white, width: width * 0.05),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 3, offset: Offset(0, 1)),
        ],
        gradient: const LinearGradient(
          colors: [Color(0xFF1A3A6B), Color(0xFF2E5C9E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: label == null
          ? null
          : Text(
              label!,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: width * 0.28,
              ),
            ),
    );
  }
}

/// An empty spot on the table where a pile would go.
class EmptyPile extends StatelessWidget {
  final double width;
  final String label;
  const EmptyPile({super.key, required this.width, required this.label});

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: width / cardAspect,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(width * 0.1),
      border: Border.all(color: Colors.white38, width: 2),
    ),
    alignment: Alignment.center,
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: TextStyle(color: Colors.white54, fontSize: width * 0.16),
    ),
  );
}

/// Colours used to show which cards belong to the same meld.
const meldColors = [
  Color(0xFF2E7D32),
  Color(0xFF6A1B9A),
  Color(0xFFEF6C00),
  Color(0xFF00838F),
];

/// Orders a hand for display: melds first (each in order), then deadwood
/// sorted by rank. Returns the cards and a meld index per card (-1 for
/// deadwood).
(List<Card>, List<int>) arrangeHand(HandAnalysis a) {
  final cards = <Card>[];
  final groups = <int>[];
  for (var i = 0; i < a.melds.length; i++) {
    for (final c in a.melds[i].cards) {
      cards.add(c);
      groups.add(i);
    }
  }
  for (final c in a.deadwood) {
    cards.add(c);
    groups.add(-1);
  }
  return (cards, groups);
}
