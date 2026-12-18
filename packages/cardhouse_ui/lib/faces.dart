import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// How the ranks and suits sit on a card face.
enum CardFaceLayout {
  /// Rank and suit in the top-left corner, one large suit in the middle.
  /// Reads well when cards overlap in a fanned hand.
  corner,

  /// Traditional pips: 2 to 10 show that many suit symbols, aces one big
  /// one, and court cards a framed letter. Indexes in two corners.
  pips,

  /// An oversized rank and suit in the corner, for small screens.
  largeIndex,
}

/// Paints the face of a card. Subclass it and override [buildFace] to
/// draw something no [CardFaceLayout] covers; the card's outer size is
/// always `width` by `width / cardAspect`.
@immutable
class CardFaceStyle {
  /// Face colour, and the colour of cards greyed out because you can't
  /// play them right now.
  final Color background;
  final Color dimmedBackground;

  /// Thin outline around every card.
  final Color border;

  /// Suit colours. Keep them standard red and black unless you are
  /// making a four-colour deck ([suitColors]).
  final Color red;
  final Color black;

  /// Per-suit overrides, e.g. a four-colour deck.
  final Map<Suit, Color>? suitColors;

  final CardFaceLayout layout;

  /// Corner radius as a fraction of the card width.
  final double radius;

  /// Font for ranks and court letters. Suits always fall back to the
  /// host app's Card Suits font so they draw as text, never as emoji.
  final String? rankFont;
  final FontWeight rankWeight;

  /// Letter spacing for ranks, as a fraction of their size ("10" gets
  /// tight on narrow cards).
  final double rankTracking;

  final bool shadow;

  const CardFaceStyle({
    this.background = const Color(0xFFFAF8F4),
    this.dimmedBackground = const Color(0xFFD9D4CA),
    this.border = const Color(0x42000000),
    this.red = const Color(0xFFC8102E),
    this.black = const Color(0xFF141414),
    this.suitColors,
    this.layout = CardFaceLayout.corner,
    this.radius = 0.1,
    this.rankFont,
    this.rankWeight = FontWeight.w600,
    this.rankTracking = -0.04,
    this.shadow = true,
  });

  /// Folding Table: Chalk faces, Inter Tight indexes, standard red and
  /// black suits.
  static const foldingTable = CardFaceStyle(rankFont: 'Inter Tight');

  /// Traditional pip faces on a warmer white.
  static const classic = CardFaceStyle(
    background: Color(0xFFFFFDF8),
    layout: CardFaceLayout.pips,
    radius: 0.08,
    rankFont: 'Inter',
    rankTracking: -0.06,
  );

  static const largePrint = CardFaceStyle(
    layout: CardFaceLayout.largeIndex,
    rankFont: 'Inter Tight',
    rankTracking: -0.08,
  );

  Color suitColor(Suit suit) => suitColors?[suit] ?? (suit.isRed ? red : black);

  static const _suitFallback = ['Card Suits'];

  TextStyle rankStyle(Suit suit, double size) => TextStyle(
    color: suitColor(suit),
    fontFamily: rankFont,
    fontFamilyFallback: _suitFallback,
    fontWeight: rankWeight,
    fontSize: size,
    height: 1,
    letterSpacing: rankTracking * size,
  );

  TextStyle suitStyle(Suit suit, double size) => TextStyle(
    color: suitColor(suit),
    fontFamily: 'Card Suits',
    fontSize: size,
    height: 1,
  );

  /// The card's rounded rectangle; [outline] and [outlineWidth] come from
  /// the table (highlights), [tint] replaces the face colour (a game may
  /// tint the card it just drew).
  BoxDecoration decoration(
    double width, {
    required bool dimmed,
    Color? outline,
    double outlineWidth = 1,
    Color? tint,
  }) => BoxDecoration(
    color: tint ?? (dimmed ? dimmedBackground : background),
    borderRadius: BorderRadius.circular(width * radius),
    border: Border.all(color: outline ?? border, width: outlineWidth),
    boxShadow: shadow
        ? const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 3,
              offset: Offset(0, 1),
            ),
          ]
        : null,
  );

  /// Everything inside the card's outline. The default draws [layout].
  Widget buildFace(BuildContext context, Card card, double width) =>
      switch (layout) {
        CardFaceLayout.corner => _index(card, width),
        CardFaceLayout.pips => _pips(card, width),
        CardFaceLayout.largeIndex => _large(card, width),
      };

  Widget _corner(Card card, double width, double rank, double suit) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(card.rankLabel, style: rankStyle(card.suit, rank), softWrap: false),
      Text(card.suit.symbol, style: suitStyle(card.suit, suit)),
    ],
  );

  Widget _index(Card card, double w) => Stack(
    children: [
      Positioned(
        left: w * 0.07,
        top: w * 0.06,
        child: _corner(card, w, w * 0.26, w * 0.22),
      ),
      Center(
        child: Padding(
          padding: EdgeInsets.only(top: w * 0.25, left: w * 0.2),
          child: Text(card.suit.symbol, style: suitStyle(card.suit, w * 0.5)),
        ),
      ),
    ],
  );

  Widget _large(Card card, double w) => Stack(
    children: [
      Positioned(
        left: w * 0.06,
        top: w * 0.04,
        child: _corner(card, w, w * 0.42, w * 0.36),
      ),
      Positioned(
        right: w * 0.08,
        bottom: w * 0.06,
        child: Text(card.suit.symbol, style: suitStyle(card.suit, w * 0.3)),
      ),
    ],
  );

  /// Pip positions in a unit box (x across, y down) for ranks 2 to 10.
  static const _pipSpots = <int, List<(double, double)>>{
    2: [(.5, 0), (.5, 1)],
    3: [(.5, 0), (.5, .5), (.5, 1)],
    4: [(0, 0), (1, 0), (0, 1), (1, 1)],
    5: [(0, 0), (1, 0), (.5, .5), (0, 1), (1, 1)],
    6: [(0, 0), (1, 0), (0, .5), (1, .5), (0, 1), (1, 1)],
    7: [(0, 0), (1, 0), (.5, .25), (0, .5), (1, .5), (0, 1), (1, 1)],
    8: [
      (0, 0), (1, 0), (.5, .25), (0, .5), //
      (1, .5), (.5, .75), (0, 1), (1, 1),
    ],
    9: [
      (0, 0), (1, 0), (0, 1 / 3), (1, 1 / 3), (.5, .5), //
      (0, 2 / 3), (1, 2 / 3), (0, 1), (1, 1),
    ],
    10: [
      (0, 0), (1, 0), (.5, 1 / 6), (0, 1 / 3), (1, 1 / 3), //
      (0, 2 / 3), (1, 2 / 3), (.5, 5 / 6), (0, 1), (1, 1),
    ],
  };

  Widget _pips(Card card, double w) {
    final h = w / 0.7;
    final corner = _corner(card, w, w * 0.17, w * 0.15);
    final children = <Widget>[
      Positioned(left: w * 0.05, top: w * 0.05, child: corner),
      Positioned(
        right: w * 0.05,
        bottom: w * 0.05,
        child: Transform.rotate(angle: pi, child: corner),
      ),
    ];
    final spots = _pipSpots[card.rank];
    if (spots != null) {
      final pip = w * 0.2;
      final left = w * 0.3, right = w * 0.7;
      final top = h * 0.17, bottom = h * 0.83;
      for (final (x, y) in spots) {
        final cx = left + (right - left) * x;
        final cy = top + (bottom - top) * y;
        Widget t = Text(card.suit.symbol, style: suitStyle(card.suit, pip));
        if (y > 0.5) t = Transform.rotate(angle: pi, child: t);
        children.add(
          Positioned(
            left: cx - pip / 2,
            top: cy - pip / 2,
            width: pip,
            height: pip,
            child: Center(child: t),
          ),
        );
      }
    } else if (card.rank == 1) {
      children.add(
        Center(
          child: Text(card.suit.symbol, style: suitStyle(card.suit, w * 0.55)),
        ),
      );
    } else {
      // Court cards: the letter and suit in a thin frame.
      final color = suitColor(card.suit);
      children.add(
        Center(
          child: Container(
            width: w * 0.56,
            height: h * 0.62,
            decoration: BoxDecoration(
              border: Border.all(color: color.withValues(alpha: 0.6)),
            ),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(card.rankLabel, style: rankStyle(card.suit, w * 0.32)),
                SizedBox(height: w * 0.03),
                Text(card.suit.symbol, style: suitStyle(card.suit, w * 0.22)),
              ],
            ),
          ),
        ),
      );
    }
    return Stack(children: children);
  }
}
