import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import '../theme/game_theme.dart';

/// Shared card widgets for every game. How they look comes from the
/// current [GameTheme]: the deck draws faces and backs, the table draws
/// highlights and empty slots. Sizes never depend on the theme.
const cardAspect = 0.7; // width / height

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
    final theme = GameTheme.of(context);
    final face = theme.face;
    return Semantics(
      label: '${Card.rankWord(card.rank)} of ${card.suit.name}',
      child: Container(
        width: width,
        height: width / cardAspect,
        decoration: face.decoration(
          width,
          dimmed: dimmed,
          outline: selectable ? theme.style.highlight : null,
          outlineWidth: selectable ? 2.5 : 1,
        ),
        child: ClipRect(child: face.buildFace(context, card, width)),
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
  Widget build(BuildContext context) {
    return GameTheme.of(context).back
        .buildBack(context, width: width, label: label, selectable: selectable);
  }
}

class EmptySlot extends StatelessWidget {
  final double width;
  final String label;
  const EmptySlot({super.key, required this.width, this.label = ''});

  @override
  Widget build(BuildContext context) {
    final style = GameTheme.of(context).style;
    return Container(
      width: width,
      height: width / cardAspect,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.1),
        border: Border.all(color: style.slot, width: 2),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(color: style.slot, fontSize: width * 0.16),
      ),
    );
  }
}

/// A face-up or face-down card slot.
Widget slotView(CardSlot slot, double width, {bool selectable = false}) =>
    slot.card == null
    ? CardBackView(width: width, selectable: selectable)
    : PlayingCardView(card: slot.card!, width: width, selectable: selectable);
