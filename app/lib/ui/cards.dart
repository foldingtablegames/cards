import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import 'brand.dart';

/// Shared card art for every game, in the Folding Table palette.
const cardAspect = 0.7; // width / height
const feltColor = BrandColors.felt;

/// Outline for cards and seats that can be acted on now.
const highlightColor = BrandColors.tableRed;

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
    final color = card.suit.isRed ? BrandColors.tableRed : BrandColors.ink;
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
          color: dimmed ? BrandColors.stone : BrandColors.chalk,
          borderRadius: BorderRadius.circular(width * 0.1),
          border: Border.all(
            color: selectable ? highlightColor : Colors.black26,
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
        color: selectable ? BrandColors.chalk : BrandColors.paper,
        width: selectable ? 3 : width * 0.05,
      ),
      boxShadow: const [
        BoxShadow(color: Colors.black38, blurRadius: 3, offset: Offset(0, 1)),
      ],
      color: BrandColors.tableRed,
    ),
    alignment: Alignment.center,
    child: label == null
        ? FoldingTableMark(width: width * 0.5, legs: BrandColors.paper)
        : Text(
            label!,
            style: TextStyle(
              color: BrandColors.chalk,
              fontFamily: displayFont,
              fontWeight: FontWeight.w600,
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
