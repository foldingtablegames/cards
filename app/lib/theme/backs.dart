import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Paints the back of a card.
///
/// The default [buildBack] draws a rounded card in [background] with a
/// [border] frame, then calls [paintBack] for the inner area, and puts an
/// optional label (an opponent's card count, the stock's deals left) on a
/// small plate in the middle. Most backs only override [paintBack].
@immutable
abstract class CardBackStyle {
  final Color background;

  /// The frame around the back, like the white margin on printed cards.
  final Color border;

  /// Frame width as a fraction of the card width.
  final double borderWidth;

  /// Corner radius as a fraction of the card width.
  final double radius;

  /// Text and plate colours for a label drawn over the back.
  final Color labelColor;
  final Color labelPlate;

  /// Frame colour when the card can be acted on (a stock you can draw
  /// from). It replaces [border], so pick one that stands out from it.
  final Color highlight;

  const CardBackStyle({
    required this.background,
    this.border = const Color(0xFFF1EEE7),
    this.borderWidth = 0.05,
    this.radius = 0.1,
    this.labelColor = const Color(0xFFFAF8F4),
    this.labelPlate = const Color(0xCC1F1E1C),
    this.highlight = const Color(0xFFFAF8F4),
  });

  /// Paints the inside of the frame. [size] is the inner area.
  void paintBack(Canvas canvas, Size size);

  /// The whole back. [selectable] cards get a [highlight] frame.
  Widget buildBack(
    BuildContext context, {
    required double width,
    String? label,
    bool selectable = false,
  }) {
    final inset = width * borderWidth;
    final outline = selectable ? highlight : null;
    return Container(
      width: width,
      height: width / 0.7,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * radius),
        border: Border.all(
          color: outline ?? border,
          width: outline != null ? max(3, inset) : inset,
        ),
        color: background,
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(max(0, width * radius - inset)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _BackPainter(this)),
            if (label != null)
              Center(
                // A band across the back, so counts stay readable on the
                // small backs drawn in opponents' seats.
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(vertical: width * 0.05),
                  color: labelPlate,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      color: labelColor,
                      fontFamily: 'Inter Tight',
                      fontWeight: FontWeight.w600,
                      fontSize: width * 0.34,
                      height: 1,
                      letterSpacing: -0.04 * width * 0.34,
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

class _BackPainter extends CustomPainter {
  final CardBackStyle style;
  _BackPainter(this.style);

  @override
  void paint(Canvas canvas, Size size) => style.paintBack(canvas, size);

  @override
  bool shouldRepaint(_BackPainter old) => old.style != style;
}

/// Repeating line patterns for [PatternBack].
enum BackPattern { plain, hatch, lattice, stripes, dots }

/// A back covered in a fine repeating pattern, with an inner rule.
class PatternBack extends CardBackStyle {
  final BackPattern pattern;
  final Color ink;

  /// Pattern spacing as a fraction of the inner width.
  final double spacing;

  /// Line width as a fraction of the inner width.
  final double stroke;

  /// Draw a thin rule just inside the frame.
  final bool innerRule;

  /// A small one-colour Folding Table mark in the top-left corner and a
  /// flipped one in the bottom-right, like the maker's mark on printed
  /// decks. Null for none. Skipped on backs too small to show it.
  final Color? cornerMark;

  /// Corner mark width as a fraction of the inner width.
  final double cornerMarkWidth;

  const PatternBack({
    required super.background,
    required this.ink,
    this.pattern = BackPattern.hatch,
    this.spacing = 0.09,
    this.stroke = 0.018,
    this.innerRule = true,
    this.cornerMark,
    this.cornerMarkWidth = 0.2,
    super.border,
    super.borderWidth,
    super.radius,
    super.labelColor,
    super.labelPlate,
    super.highlight,
  });

  /// Folding Table: Table Red with a fine diagonal hatch in a lighter red.
  static const foldingTable = PatternBack(
    background: Color(0xFFA9554A),
    ink: Color(0xFFBD6D62),
    pattern: BackPattern.hatch,
  );

  /// Classic: an ink lattice on a Paper frame.
  static const inkLattice = PatternBack(
    background: Color(0xFF2E2D2A),
    ink: Color(0xFF55524C),
    pattern: BackPattern.lattice,
    spacing: 0.11,
    cornerMark: Color(0xFF9A958C),
  );

  @override
  void paintBack(Canvas canvas, Size size) {
    final w = size.width;
    final p = Paint()
      ..color = ink
      ..strokeWidth = max(0.6, w * stroke)
      ..style = PaintingStyle.stroke;
    final step = max(3.0, w * spacing);
    final diag = size.width + size.height;
    switch (pattern) {
      case BackPattern.plain:
        break;
      case BackPattern.hatch:
      case BackPattern.lattice:
        for (var x = -size.height; x < size.width; x += step) {
          canvas.drawLine(
            Offset(x, 0),
            Offset(x + size.height, size.height),
            p,
          );
        }
        if (pattern == BackPattern.lattice) {
          for (var x = 0.0; x < diag; x += step) {
            canvas.drawLine(
              Offset(x, 0),
              Offset(x - size.height, size.height),
              p,
            );
          }
        }
      case BackPattern.stripes:
        for (var y = step / 2; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
        }
      case BackPattern.dots:
        final dot = Paint()..color = ink;
        var row = 0;
        for (var y = step / 2; y < size.height; y += step, row++) {
          for (var x = row.isOdd ? step : step / 2; x < size.width; x += step) {
            canvas.drawCircle(Offset(x, y), max(0.6, w * stroke * 1.2), dot);
          }
        }
    }
    if (innerRule) {
      final r = Paint()
        ..color = ink
        ..strokeWidth = max(0.6, w * stroke)
        ..style = PaintingStyle.stroke;
      final inset = w * 0.06;
      canvas.drawRect(
        Rect.fromLTWH(
          inset,
          inset,
          size.width - 2 * inset,
          size.height - 2 * inset,
        ),
        r,
      );
    }
    final mark = cornerMark;
    if (mark != null && size.width >= 28) {
      final mw = w * cornerMarkWidth;
      final mh = mw * 54 / 72;
      final pad = mw * 0.22;
      final inset = w * 0.06 + max(0.6, w * stroke) + pad;
      void corner() {
        // A plate of the background keeps the lattice off the mark.
        canvas.drawRect(
          Rect.fromLTWH(inset - pad, inset - pad, mw + 2 * pad, mh + 2 * pad),
          Paint()..color = background,
        );
        canvas.save();
        canvas.translate(inset, inset);
        canvas.scale(mw / 72);
        paintFoldingTableMark(canvas, top: mark, legs: mark);
        canvas.restore();
      }

      corner();
      canvas.save();
      canvas.translate(size.width, size.height);
      canvas.rotate(pi);
      corner();
      canvas.restore();
    }
  }
}

/// The Folding Table mark (a tabletop over crossed legs) centred on a
/// plain or patterned back, with an optional wordmark under it.
class LogoBack extends CardBackStyle {
  /// Tabletop and legs. Per the brand guide the legs are Ink on light
  /// grounds and Paper on dark ones, never red.
  final Color top;
  final Color legs;

  /// Mark width as a fraction of the inner width.
  final double markWidth;

  /// "Folding Table" under the mark, drawn when the card is at least
  /// [wordmarkMinWidth] logical pixels wide.
  final bool wordmark;
  final double wordmarkMinWidth;
  final Color wordmarkColor;

  /// An optional pattern behind the mark.
  final PatternBack? pattern;

  const LogoBack({
    required super.background,
    required this.top,
    required this.legs,
    this.markWidth = 0.58,
    this.wordmark = true,
    this.wordmarkMinWidth = 64,
    this.wordmarkColor = const Color(0xFF1F1E1C),
    this.pattern,
    super.border,
    super.borderWidth,
    super.radius,
    super.labelColor,
    super.labelPlate,
    super.highlight,
  });

  /// Ink back with the mark (Table Red top, Paper legs, as the brand
  /// guide asks on dark grounds) and the wordmark, on a Paper frame.
  static const foldingTable = LogoBack(
    background: Color(0xFF1F1E1C),
    top: Color(0xFFA9554A),
    legs: Color(0xFFF1EEE7),
    wordmarkColor: Color(0xFFF1EEE7),
    highlight: Color(0xFFA9554A),
    pattern: PatternBack(
      background: Color(0xFF1F1E1C),
      ink: Color(0xFF2E2C29),
      pattern: BackPattern.hatch,
    ),
  );

  @override
  void paintBack(Canvas canvas, Size size) {
    pattern?.paintBack(canvas, size);
    final mw = size.width * markWidth;
    final mh = mw * 54 / 72;
    final showWord = wordmark && size.width >= wordmarkMinWidth * 0.9;
    final wordSize = size.width * 0.13;
    final total = mh + (showWord ? wordSize * 1.9 : 0);
    final ox = (size.width - mw) / 2;
    final oy = (size.height - total) / 2;
    // Clear space behind the mark so the pattern doesn't touch it.
    if (pattern != null) {
      final pad = mw * 0.18;
      canvas.drawRect(
        Rect.fromLTWH(ox - pad, oy - pad, mw + 2 * pad, total + 2 * pad),
        Paint()..color = background,
      );
    }
    canvas.save();
    canvas.translate(ox, oy);
    canvas.scale(mw / 72);
    paintFoldingTableMark(canvas, top: top, legs: legs);
    canvas.restore();
    if (showWord) {
      final tp = TextPainter(
        text: TextSpan(
          text: 'Folding Table',
          style: TextStyle(
            color: wordmarkColor,
            fontFamily: 'Inter Tight',
            fontWeight: FontWeight.w600,
            fontSize: wordSize,
            letterSpacing: -0.02 * wordSize,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset((size.width - tp.width) / 2, oy + mh + wordSize * 0.7),
      );
    }
  }
}

/// Draws the mark on a 72 x 54 unit box at the canvas origin.
void paintFoldingTableMark(
  Canvas canvas, {
  required Color top,
  required Color legs,
}) {
  canvas.drawRect(const Rect.fromLTWH(0, 0, 72, 10), Paint()..color = top);
  final p = Paint()..color = legs;
  canvas.drawPath(
    Path()
      ..moveTo(10, 10)
      ..lineTo(20, 10)
      ..lineTo(62, 54)
      ..lineTo(52, 54)
      ..close(),
    p,
  );
  canvas.drawPath(
    Path()
      ..moveTo(52, 10)
      ..lineTo(62, 10)
      ..lineTo(20, 54)
      ..lineTo(10, 54)
      ..close(),
    p,
  );
}
