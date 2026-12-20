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

/// Display text. With no [color] it takes the colour of the text around
/// it, so it reads in light and dark mode alike.
TextStyle display(double size, {Color? color}) => TextStyle(
  fontFamily: displayFont,
  fontFamilyFallback: suitFallback,
  fontWeight: FontWeight.w600,
  fontSize: size,
  height: 1.0,
  letterSpacing: -0.03 * size,
  color: color,
);

/// The brand colours for light or dark mode (#85). Screens read them with
/// [BrandScheme.of] instead of using [BrandColors] directly, so they follow
/// the app's theme. Dark mode swaps Ink and Paper, lifts the surfaces off
/// the page with darker greys, and uses the lighter red for accents.
@immutable
class BrandScheme extends ThemeExtension<BrandScheme> {
  /// Text, lines and filled buttons.
  final Color ink;

  /// The page.
  final Color paper;

  /// Raised surfaces: cards and dialogs.
  final Color chalk;

  /// Quiet lines and fills.
  final Color stone;

  /// Secondary text.
  final Color graphite;

  /// Table Red, for accents and selection.
  final Color accent;

  const BrandScheme({
    required this.ink,
    required this.paper,
    required this.chalk,
    required this.stone,
    required this.graphite,
    required this.accent,
  });

  static const light = BrandScheme(
    ink: BrandColors.ink,
    paper: BrandColors.paper,
    chalk: BrandColors.chalk,
    stone: BrandColors.stone,
    graphite: BrandColors.graphite,
    accent: BrandColors.tableRed,
  );

  static const dark = BrandScheme(
    ink: BrandColors.paper,
    paper: Color(0xFF1A1917),
    chalk: Color(0xFF262522),
    stone: Color(0xFF45423D),
    graphite: Color(0xFFA9A59D),
    accent: BrandColors.redLight,
  );

  static BrandScheme of(BuildContext context) =>
      Theme.of(context).extension<BrandScheme>() ?? light;

  @override
  BrandScheme copyWith({
    Color? ink,
    Color? paper,
    Color? chalk,
    Color? stone,
    Color? graphite,
    Color? accent,
  }) => BrandScheme(
    ink: ink ?? this.ink,
    paper: paper ?? this.paper,
    chalk: chalk ?? this.chalk,
    stone: stone ?? this.stone,
    graphite: graphite ?? this.graphite,
    accent: accent ?? this.accent,
  );

  @override
  BrandScheme lerp(BrandScheme? other, double t) {
    if (other == null) return this;
    return BrandScheme(
      ink: Color.lerp(ink, other.ink, t)!,
      paper: Color.lerp(paper, other.paper, t)!,
      chalk: Color.lerp(chalk, other.chalk, t)!,
      stone: Color.lerp(stone, other.stone, t)!,
      graphite: Color.lerp(graphite, other.graphite, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
    );
  }
}

/// Flat, square-cornered Swiss theme on Paper, matching the website. Pass
/// `dark: true` for the dark theme (#85).
ThemeData brandTheme({bool dark = false}) {
  final b = dark ? BrandScheme.dark : BrandScheme.light;
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: b.ink,
    onPrimary: b.paper,
    primaryContainer: b.stone,
    onPrimaryContainer: b.ink,
    secondary: b.accent,
    onSecondary: dark ? BrandColors.ink : BrandColors.chalk,
    secondaryContainer: dark
        ? const Color(0xFF4A2E29)
        : const Color(0xFFEBD9D5),
    onSecondaryContainer: b.ink,
    tertiary: BrandColors.felt,
    onTertiary: BrandColors.chalk,
    error: b.accent,
    onError: dark ? BrandColors.ink : BrandColors.chalk,
    surface: b.paper,
    onSurface: b.ink,
    onSurfaceVariant: b.graphite,
    surfaceContainerLowest: b.chalk,
    surfaceContainerLow: b.chalk,
    surfaceContainer: b.chalk,
    surfaceContainerHigh: b.chalk,
    surfaceContainerHighest: b.stone,
    outline: b.ink,
    outlineVariant: b.stone,
    inverseSurface: b.ink,
    onInverseSurface: b.paper,
  );
  const square = RoundedRectangleBorder();
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: textFont,
    fontFamilyFallback: suitFallback,
    scaffoldBackgroundColor: b.paper,
    splashFactory: NoSplash.splashFactory,
    extensions: [b],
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
      backgroundColor: b.paper,
      foregroundColor: b.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: display(20, color: b.ink),
      shape: Border(bottom: BorderSide(color: b.ink)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: b.ink,
      unselectedLabelColor: b.graphite,
      indicatorColor: b.accent,
      dividerColor: b.ink,
      labelStyle: const TextStyle(
        fontFamily: textFont,
        fontWeight: FontWeight.w500,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            backgroundColor: b.ink,
            foregroundColor: b.paper,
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
                  ? b.stone
                  : s.contains(WidgetState.hovered)
                  ? b.accent
                  : b.ink,
            ),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: b.ink,
        side: BorderSide(color: b.ink, width: 1.5),
        shape: square,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: b.ink, shape: square),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: square,
        side: BorderSide(color: b.ink),
        selectedBackgroundColor: b.ink,
        selectedForegroundColor: b.paper,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(side: BorderSide(color: b.ink)),
      backgroundColor: b.paper,
    ),
    cardTheme: CardThemeData(
      color: b.chalk,
      elevation: 0,
      shape: RoundedRectangleBorder(side: BorderSide(color: b.stone)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: b.chalk,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: b.ink,
      contentTextStyle: TextStyle(color: b.paper),
      shape: const RoundedRectangleBorder(),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: const UnderlineInputBorder(),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: b.accent, width: 2),
      ),
    ),
    dividerTheme: DividerThemeData(color: b.stone, space: 1),
    listTileTheme: ListTileThemeData(iconColor: b.graphite),
  );
}

/// The mark: a Table Red tabletop over crossed legs, on a 72 x 54 box.
class FoldingTableMark extends StatelessWidget {
  final double width;

  /// The legs' colour; Ink on light pages and Paper on dark ones by default.
  final Color? legs;
  const FoldingTableMark({super.key, this.width = 36, this.legs});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: width * 54 / 72,
    child: CustomPaint(
      painter: _MarkPainter(legs ?? BrandScheme.of(context).ink),
    ),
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
      IconTheme.of(context).color ?? BrandScheme.of(context).ink,
      BlendMode.srcIn,
    ),
  );
}
