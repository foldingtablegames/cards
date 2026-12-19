import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'brand.dart';

/// A cribbage board: one track of holes per side, in groups of five, with
/// a front peg and the back peg it leapfrogged. Its size depends only on
/// the number of tracks and the width it is given, never on the scores.
class PegBoard extends StatelessWidget {
  final Map<String, Object?> data;
  final double width;

  const PegBoard({super.key, required this.data, required this.width});

  static const trackH = 22.0;

  /// How tall the board is for [data]: it depends only on the tracks.
  static double heightFor(Map<String, Object?> data) =>
      (data['tracks'] as List).length * trackH + 20;
  static const colours = [
    BrandColors.redLight,
    BrandColors.chalk,
    Color(0xFF9DB0A2), // light felt
    Color(0xFFC9A86A), // brass
  ];

  @override
  Widget build(BuildContext context) {
    final tracks = [
      for (final t in data['tracks'] as List)
        (t as Map).cast<String, Object?>(),
    ];
    final target = data['target'] as int;
    return Container(
      key: const ValueKey('pegBoard'),
      width: width,
      height: heightFor(data),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: BrandColors.ink,
        border: Border.all(color: BrandColors.ink, width: 2),
      ),
      child: Column(
        children: [
          for (var i = 0; i < tracks.length; i++)
            SizedBox(
              height: trackH,
              child: Row(
                children: [
                  SizedBox(
                    width: 84,
                    // Shrinks rather than cutting off the score.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${tracks[i]['name']} ${tracks[i]['front']}',
                        maxLines: 1,
                        style: const TextStyle(
                          color: BrandColors.paper,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: CustomPaint(
                      painter: _TrackPainter(
                        target: target,
                        front: tracks[i]['front'] as int,
                        back: tracks[i]['back'] as int,
                        colour: colours[i % colours.length],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  final int target, front, back;
  final Color colour;
  _TrackPainter({
    required this.target,
    required this.front,
    required this.back,
    required this.colour,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final holes = target - 1;
    final groups = (holes / 5).ceil();
    final gap = 3.0;
    final step = (size.width - gap * (groups - 1)) / holes;
    final y = size.height / 2;
    double x(int n) {
      // Hole n (1-based); 0 and the target sit just off each end.
      if (n <= 0) return 2;
      if (n >= target) return size.width - 2;
      final i = n - 1;
      return i * step + (i ~/ 5) * gap + step / 2;
    }

    final hole = Paint()..color = BrandColors.graphite;
    final r = max(0.8, min(step * 0.3, 2.0));
    for (var n = 1; n < target; n++) {
      canvas.drawCircle(Offset(x(n), y), r, hole);
    }
    final peg = Paint()..color = colour;
    final faded = Paint()..color = colour.withValues(alpha: 0.55);
    canvas.drawCircle(Offset(x(back), y), r + 2, faded);
    canvas.drawCircle(Offset(x(front), y), r + 2.5, peg);
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.front != front || old.back != back || old.target != target;
}
