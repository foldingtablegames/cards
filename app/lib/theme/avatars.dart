import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Draws a small picture for a player at the table.
///
/// Avatars are drawn inside the seat's name line, so they never change the
/// size of a seat. [build] must return a widget exactly [size] square, or
/// an empty one (see [NoAvatars]).
@immutable
abstract class AvatarStyle {
  /// Shown in settings.
  final String name;
  const AvatarStyle(this.name);

  /// Whether seats leave room for an avatar at all.
  bool get visible => true;

  /// [seat] is the player's seat number, stable for a whole game, so the
  /// same player keeps the same colour.
  Widget build(
    BuildContext context, {
    required String player,
    required int seat,
    required double size,
  });

  /// A stable pick from [options] for this player.
  static T pick<T>(List<T> options, String player, int seat) =>
      options[(seat + player.codeUnits.fold<int>(0, (a, b) => a + b)) %
          options.length];

  /// Up to two initials: "Ada Lovelace" is AL, "Bot 3" is B3.
  static String initials(String player) {
    final words = player
        .replaceAll(RegExp(r'\(.*?\)'), '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    if (words.length == 1) {
      final w = words.single;
      return w.substring(0, min(2, w.length)).toUpperCase();
    }
    return (words[0][0] + words[1][0]).toUpperCase();
  }
}

/// Initials on a flat square tile.
class InitialsAvatars extends AvatarStyle {
  final List<Color> tiles;
  final Color text;

  /// Round tiles instead of square ones.
  final bool round;

  const InitialsAvatars({
    required this.tiles,
    this.text = const Color(0xFFFAF8F4),
    this.round = false,
    String name = 'Initials',
  }) : super(name);

  /// Brand tiles: Table Red, Ink, Graphite, Felt and a deep red.
  static const brand = InitialsAvatars(
    tiles: [
      Color(0xFFA9554A),
      Color(0xFF1F1E1C),
      Color(0xFF6E6B65),
      Color(0xFF3F4C43),
      Color(0xFF7D3A31),
    ],
  );

  @override
  Widget build(
    BuildContext context, {
    required String player,
    required int seat,
    required double size,
  }) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AvatarStyle.pick(tiles, player, seat),
      shape: round ? BoxShape.circle : BoxShape.rectangle,
    ),
    child: Text(
      AvatarStyle.initials(player),
      maxLines: 1,
      style: TextStyle(
        color: text,
        fontFamily: 'Inter Tight',
        fontWeight: FontWeight.w600,
        fontSize: size * 0.48,
        height: 1,
        letterSpacing: -0.02 * size,
      ),
    ),
  );
}

/// A geometric shape per seat: square, circle, triangle, diamond and bar,
/// in the brand colours. Easy to tell apart at a glance.
class ShapeAvatars extends AvatarStyle {
  final List<Color> colors;
  final Color plate;

  const ShapeAvatars({
    required this.colors,
    this.plate = const Color(0xFFFAF8F4),
    String name = 'Shapes',
  }) : super(name);

  static const brand = ShapeAvatars(
    colors: [
      Color(0xFFA9554A),
      Color(0xFF1F1E1C),
      Color(0xFF5A6B5F),
      Color(0xFF6E6B65),
    ],
  );

  @override
  Widget build(
    BuildContext context, {
    required String player,
    required int seat,
    required double size,
  }) => Container(
    width: size,
    height: size,
    color: plate,
    child: CustomPaint(
      painter: _ShapePainter(
        shape: seat % 5,
        color: colors[(seat ~/ 5 + seat) % colors.length],
      ),
    ),
  );
}

class _ShapePainter extends CustomPainter {
  final int shape;
  final Color color;
  _ShapePainter({required this.shape, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final p = Paint()..color = color;
    final r = Rect.fromLTWH(s * 0.2, s * 0.2, s * 0.6, s * 0.6);
    switch (shape) {
      case 0:
        canvas.drawRect(r, p);
      case 1:
        canvas.drawOval(r, p);
      case 2:
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.5, s * 0.18)
            ..lineTo(s * 0.84, s * 0.8)
            ..lineTo(s * 0.16, s * 0.8)
            ..close(),
          p,
        );
      case 3:
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.5, s * 0.14)
            ..lineTo(s * 0.86, s * 0.5)
            ..lineTo(s * 0.5, s * 0.86)
            ..lineTo(s * 0.14, s * 0.5)
            ..close(),
          p,
        );
      default:
        canvas.drawRect(
          Rect.fromLTWH(s * 0.16, s * 0.38, s * 0.68, s * 0.24),
          p,
        );
    }
  }

  @override
  bool shouldRepaint(_ShapePainter old) =>
      old.shape != shape || old.color != color;
}

/// No avatars: seats show names only.
class NoAvatars extends AvatarStyle {
  const NoAvatars() : super('None');

  @override
  bool get visible => false;

  @override
  Widget build(
    BuildContext context, {
    required String player,
    required int seat,
    required double size,
  }) => const SizedBox.shrink();
}
