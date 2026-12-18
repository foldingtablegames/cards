import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import 'avatars.dart';
import 'backs.dart';
import 'faces.dart';

export 'avatars.dart';
export 'backs.dart';
export 'faces.dart';

/// The look of the cards: how faces are drawn and what is on the back.
///
/// A deck never changes a card's size or proportions, only how it is
/// painted, so switching decks mid-game never moves anything on the table.
@immutable
class DeckTheme {
  /// Stable id, saved in settings. Never rename a shipped id.
  final String id;
  final String name;
  final String description;
  final CardFaceStyle face;
  final CardBackStyle back;

  const DeckTheme({
    required this.id,
    required this.name,
    this.description = '',
    required this.face,
    required this.back,
  });

  /// The same deck with a different back (or face).
  DeckTheme copyWith({
    String? id,
    String? name,
    String? description,
    CardFaceStyle? face,
    CardBackStyle? back,
  }) => DeckTheme(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    face: face ?? this.face,
    back: back ?? this.back,
  );
}

/// The colours of the play surface and of everything drawn on it: text,
/// seats, highlights, empty card slots, buttons and panels.
///
/// The app chrome around the table (app bar, home screen, dialogs) keeps
/// the Folding Table brand theme.
@immutable
class TableStyle {
  /// Light or dark: decides contrast for controls drawn on the table.
  final Brightness brightness;

  /// Solid colour behind [surface], also used by the scaffold.
  final Color background;

  /// What is painted on the play surface: a colour, a gradient or an
  /// image ([DecorationImage] with an asset). Defaults to [background].
  final BoxDecoration? surface;

  /// Main text on the table: the status line and seat names.
  final Color text;

  /// Secondary text: seat details, your own seat line, pile labels.
  final Color textMuted;

  /// The quietest text: labels of seat piles, last actions.
  final Color textFaint;

  /// Opponent seat box, and the same box when that player is to act.
  final Color seat;
  final Color seatActive;

  /// Outline of the seat that is to act.
  final Color seatActiveBorder;

  /// Outline on cards and piles you can act on now.
  final Color highlight;

  /// Outline and label of an empty card slot.
  final Color slot;

  /// Bars drawn on the table (the Solitaire score bar).
  final Color bar;

  /// Panels floating over the table (the game-over box).
  final Color panel;
  final Color onPanel;

  /// Filled buttons on the table, and their hover colour.
  final Color button;
  final Color onButton;
  final Color buttonHover;

  const TableStyle({
    required this.brightness,
    required this.background,
    this.surface,
    required this.text,
    required this.textMuted,
    required this.textFaint,
    required this.seat,
    required this.seatActive,
    required this.seatActiveBorder,
    required this.highlight,
    required this.slot,
    required this.bar,
    required this.panel,
    required this.onPanel,
    required this.button,
    required this.onButton,
    required this.buttonHover,
  });

  BoxDecoration get decoration => surface ?? BoxDecoration(color: background);
}

/// A table: its [style] and the avatar style it suggests.
@immutable
class TableTheme {
  final String id;
  final String name;
  final String description;
  final TableStyle style;

  /// Avatars used when the player leaves the Avatars setting on "Match
  /// table".
  final AvatarStyle avatars;

  const TableTheme({
    required this.id,
    required this.name,
    this.description = '',
    required this.style,
    required this.avatars,
  });
}

/// What the table is drawn with right now: one deck, one table and one
/// avatar style. Read it with [GameTheme.of].
@immutable
class GameThemeData {
  final DeckTheme deck;
  final TableTheme table;
  final AvatarStyle avatars;

  const GameThemeData({
    required this.deck,
    required this.table,
    required this.avatars,
  });

  GameThemeData copyWithDeck(DeckTheme deck) =>
      GameThemeData(deck: deck, table: table, avatars: avatars);

  GameThemeData copyWithTable(TableTheme table, {AvatarStyle? avatars}) =>
      GameThemeData(deck: deck, table: table, avatars: avatars ?? this.avatars);

  CardFaceStyle get face => deck.face;
  CardBackStyle get back => deck.back;
  TableStyle get style => table.style;

  /// The Material theme for widgets drawn on the table (buttons, icon
  /// buttons), derived from [base] (usually the brand theme).
  ThemeData tableMaterialTheme(ThemeData base) {
    final s = style;
    const square = RoundedRectangleBorder();
    return base.copyWith(
      filledButtonTheme: FilledButtonThemeData(
        style:
            FilledButton.styleFrom(
              foregroundColor: s.onButton,
              shape: square,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
              textStyle: base.filledButtonTheme.style?.textStyle?.resolve({}),
            ).copyWith(
              backgroundColor: WidgetStateProperty.resolveWith(
                (st) => st.contains(WidgetState.disabled)
                    ? s.slot
                    : st.contains(WidgetState.hovered)
                    ? s.buttonHover
                    : s.button,
              ),
            ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: s.text,
          disabledForegroundColor: s.textFaint,
        ),
      ),
    );
  }
}

/// Makes a [GameThemeData] available below it. Widgets with no
/// [GameTheme] above them (tests, previews) get [GameThemes.fallback].
class GameTheme extends InheritedWidget {
  final GameThemeData data;

  const GameTheme({super.key, required this.data, required super.child});

  static GameThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameTheme>()?.data ??
      GameThemes.fallback;

  @override
  bool updateShouldNotify(GameTheme old) => old.data != data;
}

/// The built-in decks, tables and avatars, and the place to register your
/// own. See the developer guide "Themes" for a walk-through.
abstract final class GameThemes {
  static final List<DeckTheme> _decks = [...builtInDecks];
  static final List<TableTheme> _tables = [...builtInTables];
  static final Map<String, AvatarStyle> _avatars = {...builtInAvatars};

  static List<DeckTheme> get decks => List.unmodifiable(_decks);
  static List<TableTheme> get tables => List.unmodifiable(_tables);

  /// Avatar styles by id, in the order they are offered.
  static Map<String, AvatarStyle> get avatars => Map.unmodifiable(_avatars);

  /// Adds (or replaces, by id) a deck. Call before `runApp`.
  static void registerDeck(DeckTheme deck) {
    _decks.removeWhere((d) => d.id == deck.id);
    _decks.add(deck);
  }

  static void registerTable(TableTheme table) {
    _tables.removeWhere((t) => t.id == table.id);
    _tables.add(table);
  }

  static void registerAvatars(String id, AvatarStyle style) =>
      _avatars[id] = style;

  static DeckTheme deck(String? id) =>
      _decks.where((d) => d.id == id).firstOrNull ?? foldingTableDeck;

  static TableTheme table(String? id) =>
      _tables.where((t) => t.id == id).firstOrNull ?? feltTable;

  /// The avatar style for [id], or the table's own when [id] is null or
  /// unknown.
  static AvatarStyle avatarsFor(String? id, TableTheme table) =>
      _avatars[id] ?? table.avatars;

  /// The Folding Table default: brand faces and backs on the felt table.
  static const fallback = GameThemeData(
    deck: foldingTableDeck,
    table: feltTable,
    avatars: InitialsAvatars.brand,
  );
}

// ------------------------------------------------------------ built-ins

/// The Folding Table default deck. Swiss index faces in standard red and
/// black, and a Table Red back with a fine diagonal hatch.
const foldingTableDeck = DeckTheme(
  id: 'folding-table',
  name: 'Folding Table',
  description: 'Clean index faces in red and black, hatched Table Red back.',
  face: CardFaceStyle.foldingTable,
  back: PatternBack.foldingTable,
);

/// The Folding Table deck with the logo on the back.
const foldingTableLogoDeck = DeckTheme(
  id: 'folding-table-logo',
  name: 'Folding Table logo',
  description: 'The same faces, with the Folding Table mark on the back.',
  face: CardFaceStyle.foldingTable,
  back: LogoBack.foldingTable,
);

/// Traditional pip layouts for 2 to 10, and a quiet ink lattice back.
const classicDeck = DeckTheme(
  id: 'classic',
  name: 'Classic',
  description: 'Traditional pip layouts and an ink lattice back.',
  face: CardFaceStyle.classic,
  back: PatternBack.inkLattice,
);

/// Oversized rank and suit, easy to read on small screens.
const largePrintDeck = DeckTheme(
  id: 'large-print',
  name: 'Large print',
  description: 'Big ranks and suits for small screens.',
  face: CardFaceStyle.largePrint,
  back: PatternBack.foldingTable,
);

const builtInDecks = [
  foldingTableDeck,
  foldingTableLogoDeck,
  classicDeck,
  largePrintDeck,
];

/// Brand colours, repeated here so themes have no dependency on the UI.
abstract final class _C {
  static const ink = Color(0xFF1F1E1C);
  static const paper = Color(0xFFF1EEE7);
  static const chalk = Color(0xFFFAF8F4);
  static const stone = Color(0xFFD9D4CA);
  static const graphite = Color(0xFF6E6B65);
  static const tableRed = Color(0xFFA9554A);
  static const redLight = Color(0xFFD9897D);
  static const felt = Color(0xFF5A6B5F);
}

/// The Folding Table default table: Felt green, chalk text, Table Red
/// highlights and ink buttons.
const feltTable = TableTheme(
  id: 'felt',
  name: 'Felt',
  description: 'The Folding Table green, as on the website.',
  avatars: InitialsAvatars.brand,
  style: TableStyle(
    brightness: Brightness.dark,
    background: _C.felt,
    surface: BoxDecoration(
      gradient: RadialGradient(
        radius: 1.1,
        colors: [Color(0xFF627466), _C.felt, Color(0xFF4E5E53)],
        stops: [0, 0.6, 1],
      ),
    ),
    text: Colors.white,
    textMuted: Colors.white70,
    textFaint: Colors.white60,
    seat: Color(0x2E000000),
    seatActive: Color(0x59000000),
    seatActiveBorder: _C.chalk,
    highlight: _C.tableRed,
    slot: Colors.white38,
    bar: Colors.black26,
    panel: _C.chalk,
    onPanel: _C.ink,
    button: _C.ink,
    onButton: _C.paper,
    buttonHover: _C.tableRed,
  ),
);

/// A light table on Paper, like the home screen.
const paperTable = TableTheme(
  id: 'paper',
  name: 'Paper',
  description: 'A light table in Paper and Stone.',
  avatars: ShapeAvatars.brand,
  style: TableStyle(
    brightness: Brightness.light,
    background: _C.paper,
    text: _C.ink,
    textMuted: _C.graphite,
    textFaint: Color(0xFF8C8880),
    seat: Color(0xFFE6E2D9),
    seatActive: _C.stone,
    seatActiveBorder: _C.ink,
    highlight: _C.tableRed,
    slot: Color(0xFFB9B3A8),
    bar: _C.stone,
    panel: _C.chalk,
    onPanel: _C.ink,
    button: _C.ink,
    onButton: _C.paper,
    buttonHover: _C.tableRed,
  ),
);

/// A dark table in Ink, for low light.
const inkTable = TableTheme(
  id: 'ink',
  name: 'Ink',
  description: 'A dark table for low light.',
  avatars: InitialsAvatars.brand,
  style: TableStyle(
    brightness: Brightness.dark,
    background: _C.ink,
    surface: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF2A2926), _C.ink],
      ),
    ),
    text: _C.chalk,
    textMuted: Color(0xFFB8B3AA),
    textFaint: Color(0xFF8C8880),
    seat: Color(0x14FFFFFF),
    seatActive: Color(0x29FFFFFF),
    seatActiveBorder: _C.redLight,
    highlight: _C.redLight,
    slot: Color(0x52FFFFFF),
    bar: Color(0x14FFFFFF),
    panel: _C.chalk,
    onPanel: _C.ink,
    button: _C.tableRed,
    onButton: _C.chalk,
    buttonHover: Color(0xFFBD6A5E),
  ),
);

const builtInTables = [feltTable, paperTable, inkTable];

const builtInAvatars = <String, AvatarStyle>{
  'initials': InitialsAvatars.brand,
  'shapes': ShapeAvatars.brand,
  'none': NoAvatars(),
};

/// Colour of a suit in a face style; handy for custom widgets.
Color suitColor(BuildContext context, Suit suit) =>
    GameTheme.of(context).face.suitColor(suit);
