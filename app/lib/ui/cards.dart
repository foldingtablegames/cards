import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// Shared card art for every game. Same look as Gin Rummy's cards.
const cardAspect = 0.7; // width / height
const feltColor = Color(0xFF1E5E3A);

class PlayingCardView extends StatelessWidget {
  final Card card;
  final double width;
  final bool selectable;
  final bool dimmed;

  const PlayingCardView({
    super.key,
    required this.card,
    required this.width,
    this.selectable = false,
    this.dimmed = false,
  });

  @override
  Widget build(BuildContext context) {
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
      label: '${Card.rankWord(card.rank)} of ${card.suit.name}',
      child: Container(
        width: width,
        height: width / cardAspect,
        decoration: BoxDecoration(
          color: dimmed ? const Color(0xFFE0E0E0) : Colors.white,
          borderRadius: BorderRadius.circular(width * 0.1),
          border: Border.all(
            color: selectable ? const Color(0xFFFFC107) : Colors.black26,
            width: selectable ? 2.5 : 1,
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

class CardBackView extends StatelessWidget {
  final double width;
  final String? label;
  final bool selectable;

  const CardBackView({
    super.key,
    required this.width,
    this.label,
    this.selectable = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: width / cardAspect,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(width * 0.1),
      border: Border.all(
        color: selectable ? const Color(0xFFFFC107) : Colors.white,
        width: selectable ? 3 : width * 0.05,
      ),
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
              fontSize: width * 0.26,
            ),
          ),
  );
}

class EmptySlot extends StatelessWidget {
  final double width;
  final String label;
  const EmptySlot({super.key, required this.width, this.label = ''});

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

/// A face-up or face-down card slot.
Widget slotView(CardSlot slot, double width, {bool selectable = false}) =>
    slot.card == null
    ? CardBackView(width: width, selectable: selectable)
    : PlayingCardView(card: slot.card!, width: width, selectable: selectable);
