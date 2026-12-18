import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Folding Table brand palette (see assets/brand/tokens).
abstract final class BrandColors {
  static const ink = Color(0xFF1F1E1C);
  static const paper = Color(0xFFF1EEE7);
  static const chalk = Color(0xFFFAF8F4);
  static const stone = Color(0xFFD9D4CA);
  static const graphite = Color(0xFF6E6B65);
  static const tableRed = Color(0xFFA9554A);
  static const felt = Color(0xFF5A6B5F);

  /// A lighter red for accents on Ink and Felt grounds.
  static const redLight = Color(0xFFD9897D);
}

/// Display type: Inter Tight Semibold, tight tracking, as on the website.
const displayFont = 'Inter Tight';
const textFont = 'Inter';

/// Inter has no card suits; this subset draws them as text, not emoji.
const suitFallback = ['Card Suits'];

TextStyle display(double size, {Color color = BrandColors.ink}) => TextStyle(
  fontFamily: displayFont,
  fontFamilyFallback: suitFallback,
  fontWeight: FontWeight.w600,
  fontSize: size,
  height: 1.0,
  letterSpacing: -0.03 * size,
  color: color,
);

/// Flat, square-cornered Swiss theme on Paper, matching the website.
ThemeData brandTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: BrandColors.ink,
    onPrimary: BrandColors.paper,
    primaryContainer: BrandColors.stone,
    onPrimaryContainer: BrandColors.ink,
    secondary: BrandColors.tableRed,
    onSecondary: BrandColors.chalk,
    secondaryContainer: Color(0xFFEBD9D5),
    onSecondaryContainer: BrandColors.ink,
    tertiary: BrandColors.felt,
    onTertiary: BrandColors.chalk,
    error: BrandColors.tableRed,
    onError: BrandColors.chalk,
    surface: BrandColors.paper,
    onSurface: BrandColors.ink,
    onSurfaceVariant: BrandColors.graphite,
    surfaceContainerLowest: BrandColors.chalk,
    surfaceContainerLow: BrandColors.chalk,
    surfaceContainer: BrandColors.chalk,
    surfaceContainerHigh: BrandColors.chalk,
    surfaceContainerHighest: BrandColors.stone,
    outline: BrandColors.ink,
    outlineVariant: BrandColors.stone,
    inverseSurface: BrandColors.ink,
    onInverseSurface: BrandColors.paper,
  );
  const square = RoundedRectangleBorder();
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: textFont,
    fontFamilyFallback: suitFallback,
    scaffoldBackgroundColor: BrandColors.paper,
    splashFactory: NoSplash.splashFactory,
  );
  TextStyle? head(TextStyle? s) => s?.copyWith(
    fontFamily: displayFont,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.02 * (s.fontSize ?? 16),
  );
  final t = base.textTheme;
  return base.copyWith(
    textTheme: t.copyWith(
      displayLarge: head(t.displayLarge),
      displayMedium: head(t.displayMedium),
      displaySmall: head(t.displaySmall),
      headlineLarge: head(t.headlineLarge),
      headlineMedium: head(t.headlineMedium),
      headlineSmall: head(t.headlineSmall),
      titleLarge: head(t.titleLarge),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: BrandColors.paper,
      foregroundColor: BrandColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: display(20),
      shape: const Border(bottom: BorderSide(color: BrandColors.ink)),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: BrandColors.ink,
      unselectedLabelColor: BrandColors.graphite,
      indicatorColor: BrandColors.tableRed,
      dividerColor: BrandColors.ink,
      labelStyle: TextStyle(fontFamily: textFont, fontWeight: FontWeight.w500),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            backgroundColor: BrandColors.ink,
            foregroundColor: BrandColors.paper,
            shape: square,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
            textStyle: const TextStyle(
              fontFamily: displayFont,
              fontFamilyFallback: suitFallback,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ).copyWith(
            backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.disabled)
                  ? BrandColors.stone
                  : s.contains(WidgetState.hovered)
                  ? BrandColors.tableRed
                  : BrandColors.ink,
            ),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: BrandColors.ink,
        side: const BorderSide(color: BrandColors.ink, width: 1.5),
        shape: square,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: BrandColors.ink,
        shape: square,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: square,
        side: const BorderSide(color: BrandColors.ink),
        selectedBackgroundColor: BrandColors.ink,
        selectedForegroundColor: BrandColors.paper,
      ),
    ),
    chipTheme: const ChipThemeData(
      shape: RoundedRectangleBorder(side: BorderSide(color: BrandColors.ink)),
      backgroundColor: BrandColors.paper,
    ),
    cardTheme: const CardThemeData(
      color: BrandColors.chalk,
      elevation: 0,
      shape: RoundedRectangleBorder(side: BorderSide(color: BrandColors.stone)),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: BrandColors.chalk,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: BrandColors.ink,
      contentTextStyle: TextStyle(color: BrandColors.paper),
      shape: RoundedRectangleBorder(),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: UnderlineInputBorder(),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: BrandColors.tableRed, width: 2),
      ),
    ),
    dividerTheme: const DividerThemeData(color: BrandColors.stone, space: 1),
    listTileTheme: const ListTileThemeData(iconColor: BrandColors.graphite),
  );
}

/// The mark: a Table Red tabletop over crossed legs, on a 72 x 54 box.
class FoldingTableMark extends StatelessWidget {
  final double width;
  final Color legs;
  const FoldingTableMark({
    super.key,
    this.width = 36,
    this.legs = BrandColors.ink,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: width * 54 / 72,
    child: CustomPaint(painter: _MarkPainter(legs)),
  );
}

class _MarkPainter extends CustomPainter {
  final Color legs;
  _MarkPainter(this.legs);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 72;
    canvas.scale(s);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 72, 10),
      Paint()..color = BrandColors.tableRed,
    );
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

  @override
  bool shouldRepaint(_MarkPainter old) => old.legs != legs;
}

/// The GitHub mark (Feather's github icon, stroke-drawn so it follows the
/// current icon colour). Links the header back to the source repository.
class GithubMarkIcon extends StatelessWidget {
  final double size;

  const GithubMarkIcon({super.key, this.size = 24});

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/github.svg',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(
      IconTheme.of(context).color ?? BrandColors.ink,
      BlendMode.srcIn,
    ),
  );
}
