import 'package:cardhouse_core/cardhouse_core.dart' as core;
import 'package:cardhouse_ui/cardhouse_ui.dart' as ui;
import 'package:material_ui/material_ui.dart' hide Card;

import '../engine/engine.dart';

const cardAspect = 0.7; // width / height

/// The gin card as the shared deck art draws it: the engine encodes cards
/// exactly like `cardhouse_core` (rank 1..13, suits in the same order), so
/// faces come from the player's chosen theme.
core.Card asCoreCard(Card card) =>
    core.Card(card.rank, core.Suit.values[card.suit.index]);

/// A face-up playing card, drawn with the current deck theme.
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
    final theme = ui.GameTheme.of(context);
    final face = theme.face;
    return Semantics(
      label: '${card.rankLabel} of ${card.suit.name}',
      child: Container(
        width: width,
        height: width / cardAspect,
        decoration: face.decoration(
          width,
          dimmed: false,
          tint: highlighted ? const Color(0xFFFFF8E1) : null,
          outline: selected ? theme.style.highlight : meldColor,
          outlineWidth: selected ? 3 : (meldColor != null ? 2.5 : 1),
        ),
        child: ClipRect(
          child: face.buildFace(context, asCoreCard(card), width),
        ),
      ),
    );
  }
}

/// The back of a card, drawn with the current deck theme.
class CardBack extends StatelessWidget {
  final double width;
  final String? label;

  const CardBack({super.key, required this.width, this.label});

  @override
  Widget build(BuildContext context) =>
      ui.GameTheme.of(context).back
          .buildBack(context, width: width, label: label);
}

/// An empty spot on the table where a pile would go.
class EmptyPile extends StatelessWidget {
  final double width;
  final String label;
  const EmptyPile({super.key, required this.width, required this.label});

  @override
  Widget build(BuildContext context) {
    final style = ui.GameTheme.of(context).style;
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
        style: TextStyle(color: style.textMuted, fontSize: width * 0.16),
      ),
    );
  }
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
