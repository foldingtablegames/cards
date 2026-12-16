import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_ui/cardhouse_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import 'brand.dart';

/// Shows the suit picker for [moves], which all share one
/// [MoveOption.choice], and returns the id of the move picked, or null if
/// the player backed out.
///
/// Every game that asks for a suit (a wild eight, naming trump, a bridge
/// bid) uses this one overlay: the four suits as card-stock diamonds set
/// out in a diamond, with the instructions underneath. Suits the player
/// can't pick right now stay in place, greyed out, so the shape never
/// changes. A no-trump move (suit `N`) sits in the middle.
Future<String?> showSuitPicker(BuildContext context, List<MoveOption> moves) {
  assert(moves.isNotEmpty && moves.every((m) => m.picksSuit));
  final theme = GameTheme.of(context);
  final first = moves.first;
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Back',
    barrierColor: Colors.black.withValues(alpha: 0.55),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (ctx, _, _) => GameTheme(
      data: theme,
      child: SuitPicker(
        title: first.choice!,
        hint: first.hint ?? 'Pick a suit.',
        moves: moves,
        onPicked: (id) => Navigator.pop(ctx, id),
        onCancel: () => Navigator.pop(ctx),
      ),
    ),
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// The suits clockwise from the top. Colours alternate round the diamond.
const _order = ['S', 'H', 'C', 'D'];

/// The picker panel itself; [showSuitPicker] puts it in an overlay.
class SuitPicker extends StatelessWidget {
  final String title;
  final String hint;
  final List<MoveOption> moves;
  final ValueChanged<String> onPicked;
  final VoidCallback onCancel;

  const SuitPicker({
    super.key,
    required this.title,
    required this.hint,
    required this.moves,
    required this.onPicked,
    required this.onCancel,
  });

  MoveOption? _move(String suit) =>
      moves.where((m) => m.suit == suit).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final theme = GameTheme.of(context);
    final style = theme.style;
    final screen = MediaQuery.sizeOf(context);
    final noTrump = moves.any((m) => m.suit == 'N');
    final hasCenter = noTrump;
    // Tile side: big enough to hit with a thumb, small enough for a phone
    // held sideways.
    final side = min(
      84.0,
      min(screen.width - 96, screen.height - 260).clamp(120.0, 400.0) / 3.1,
    );
    final gap = hasCenter ? side * 0.56 : side * 0.12;
    final r = (side + gap) / sqrt2; // centre of the diamond to a tile
    final extent = 2 * r + side * sqrt2;

    Offset at(int i) => switch (i) {
      0 => Offset(0, -r),
      1 => Offset(r, 0),
      2 => Offset(0, r),
      _ => Offset(-r, 0),
    };

    final keys = <ShortcutActivator, VoidCallback>{
      for (final s in [..._order, 'N'])
        if (_move(s) case final m?)
          SingleActivator(
            LogicalKeyboardKey(s.toLowerCase().codeUnitAt(0)),
          ): () =>
              onPicked(m.id),
    };

    return CallbackShortcuts(
      bindings: keys,
      child: FocusScope(
        autofocus: true,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Material(
              color: style.panel,
              elevation: 12,
              shadowColor: Colors.black54,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: max(320, extent + 48)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: display(22, color: style.onPanel),
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: Container(
                          width: 28,
                          height: 2,
                          color: style.highlight,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: SizedBox(
                          width: extent,
                          height: extent,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              for (var i = 0; i < 4; i++)
                                Positioned(
                                  left:
                                      extent / 2 + at(i).dx - side * sqrt2 / 2,
                                  top: extent / 2 + at(i).dy - side * sqrt2 / 2,
                                  child: _SuitTile(
                                    suit: SuitInfo.fromLetter(_order[i]),
                                    side: side,
                                    move: _move(_order[i]),
                                    onPicked: onPicked,
                                  ),
                                ),
                              if (hasCenter)
                                Positioned(
                                  left: extent / 2 - side * 0.38,
                                  top: extent / 2 - side * 0.38,
                                  child: _NoTrumpTile(
                                    size: side * 0.76,
                                    move: _move('N'),
                                    onPicked: onPicked,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        hint,
                        key: const ValueKey('suitPickerHint'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: textFont,
                          fontFamilyFallback: suitFallback,
                          fontSize: 15,
                          height: 1.35,
                          color: style.onPanel,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Center(
                        child: TextButton(
                          onPressed: onCancel,
                          style: TextButton.styleFrom(
                            foregroundColor: style.onPanel.withValues(
                              alpha: 0.7,
                            ),
                          ),
                          child: const Text('Back'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One suit: a square of card stock turned on its point, with the pip
/// upright in the middle and the suit's name under it.
class _SuitTile extends StatefulWidget {
  final Suit suit;
  final double side;
  final MoveOption? move;
  final ValueChanged<String> onPicked;

  const _SuitTile({
    required this.suit,
    required this.side,
    required this.move,
    required this.onPicked,
  });

  @override
  State<_SuitTile> createState() => _SuitTileState();
}

class _SuitTileState extends State<_SuitTile> {
  bool _hot = false;

  @override
  Widget build(BuildContext context) {
    final theme = GameTheme.of(context);
    final face = theme.face;
    final style = theme.style;
    final side = widget.side;
    final move = widget.move;
    final enabled = move != null;
    final name =
        '${widget.suit.name[0].toUpperCase()}${widget.suit.name.substring(1)}';
    final box = side * sqrt2;

    final tile = AnimatedScale(
      scale: _hot ? 1.06 : 1,
      duration: const Duration(milliseconds: 120),
      child: SizedBox(
        width: box,
        height: box,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.rotate(
              angle: pi / 4,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: side,
                height: side,
                decoration: BoxDecoration(
                  color: enabled ? face.background : face.dimmedBackground,
                  borderRadius: BorderRadius.circular(side * 0.08),
                  border: Border.all(
                    color: _hot ? style.highlight : face.border,
                    width: _hot ? 2.5 : 1,
                  ),
                  boxShadow: enabled && face.shadow
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: _hot ? 0.28 : 0.18,
                            ),
                            blurRadius: _hot ? 8 : 3,
                            offset: Offset(0, _hot ? 3 : 1),
                          ),
                        ]
                      : null,
                ),
              ),
            ),
            Opacity(
              opacity: enabled ? 1 : 0.3,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.suit.symbol,
                    style: face.suitStyle(widget.suit, side * 0.5),
                  ),
                  SizedBox(height: side * 0.04),
                  // Never wraps: long names shrink to fit small tiles.
                  SizedBox(
                    width: side * 0.9,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name.toUpperCase(),
                        style: TextStyle(
                          fontFamily: textFont,
                          fontSize: max(8, side * 0.1),
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          color: const Color(0xFF6E6B65),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: enabled ? name : '$name, not available',
      excludeSemantics: true,
      child: _Hit(
        enabled: enabled,
        onHot: (h) => setState(() => _hot = h),
        onTap: enabled ? () => widget.onPicked(move.id) : null,
        // Only the diamond itself is tappable, not the corners of its
        // square box, so neighbouring tiles never steal a tap.
        shape: _DiamondClipper(),
        child: tile,
      ),
    );
  }
}

/// No trump, in the middle of the diamond.
class _NoTrumpTile extends StatefulWidget {
  final double size;
  final MoveOption? move;
  final ValueChanged<String> onPicked;

  const _NoTrumpTile({
    required this.size,
    required this.move,
    required this.onPicked,
  });

  @override
  State<_NoTrumpTile> createState() => _NoTrumpTileState();
}

class _NoTrumpTileState extends State<_NoTrumpTile> {
  bool _hot = false;

  @override
  Widget build(BuildContext context) {
    final theme = GameTheme.of(context);
    final face = theme.face;
    final style = theme.style;
    final move = widget.move;
    final enabled = move != null;
    final size = widget.size;
    return Semantics(
      button: true,
      enabled: enabled,
      label: enabled ? 'No trump' : 'No trump, not available',
      excludeSemantics: true,
      child: _Hit(
        enabled: enabled,
        onHot: (h) => setState(() => _hot = h),
        onTap: enabled ? () => widget.onPicked(move.id) : null,
        shape: _CircleClipper(),
        child: AnimatedScale(
          scale: _hot ? 1.08 : 1,
          duration: const Duration(milliseconds: 120),
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: enabled ? face.background : face.dimmedBackground,
              border: Border.all(
                color: _hot ? style.highlight : face.border,
                width: _hot ? 2.5 : 1,
              ),
              boxShadow: enabled && face.shadow
                  ? const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Opacity(
              opacity: enabled ? 1 : 0.3,
              child: Text('NT', style: display(size * 0.36, color: face.black)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tap, hover and keyboard focus for a tile whose hit area is [shape].
class _Hit extends StatelessWidget {
  final bool enabled;
  final ValueChanged<bool> onHot;
  final VoidCallback? onTap;
  final CustomClipper<Path> shape;
  final Widget child;

  const _Hit({
    required this.enabled,
    required this.onHot,
    required this.onTap,
    required this.shape,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    // The clip only shapes hit testing (and so hover): painting is left
    // alone so shadows and the hover lift can spill over.
    return ClipPath(
      clipper: shape,
      clipBehavior: Clip.none,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onShowHoverHighlight: onHot,
        onShowFocusHighlight: onHot,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => onTap?.call(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: child,
        ),
      ),
    );
  }
}

/// A diamond filling its box: the tile's real outline.
class _DiamondClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(s.width / 2, 0)
    ..lineTo(s.width, s.height / 2)
    ..lineTo(s.width / 2, s.height)
    ..lineTo(0, s.height / 2)
    ..close();

  @override
  bool shouldReclip(_DiamondClipper old) => false;
}

class _CircleClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()..addOval(Offset.zero & s);

  @override
  bool shouldReclip(_CircleClipper old) => false;
}
