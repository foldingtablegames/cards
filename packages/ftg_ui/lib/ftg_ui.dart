/// Shared look and feel for Folding Table games: the theme system
/// (decks, tables and avatars, chosen in the app's Appearance screen)
/// and the card widgets every table draws with.
///
/// The host app must bundle the `Card Suits` font (see the app's
/// pubspec.yaml); without it suit symbols fall back to the system font.
library;

export 'avatars.dart';
export 'backs.dart';
export 'cards.dart';
export 'faces.dart';
export 'game_theme.dart';
export 'legacy_prefs.dart';
export 'theme_settings.dart';
