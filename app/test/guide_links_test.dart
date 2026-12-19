import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/ui/game_screen.dart';
import 'package:ftg/ui/guide_links.dart';
import 'package:ftg/session/local_session.dart';
import 'package:ftg/ui/solitaire_screen.dart';
import 'package:ftg/ui/table_screen.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every playable game links to its rules page (#81, #82)', () {
    for (final g in gameCatalog.where((g) => g.status == GameStatus.playable)) {
      final url = guideUrl(g).toString();
      expect(url, startsWith('https://foldingtable.games/games/'));
      expect(url, endsWith('.html'));
    }
    expect(
      guideUrl(gameInfo('spades')).toString(),
      'https://foldingtable.games/games/spades.html',
    );
    // Solitaire variants share the Solitaire page.
    expect(
      guideUrl(gameInfo('freecell')).toString(),
      'https://foldingtable.games/games/solitaire.html',
    );
  });

  testWidgets('a game\'s setup screen has a How to play button (#82)', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: GameScreen(game: gameInfo('hearts'))),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('howToPlay')), findsOneWidget);
    expect(find.text('How to play Hearts'), findsOneWidget);
  });

  testWidgets('the Solitaire screen has a How to play button (#82)', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SolitaireScreen()));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('How to play Solitaire'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('How to play Solitaire'), findsOneWidget);
  });

  testWidgets('a running game has a ? button for its rules (#81)', (
    tester,
  ) async {
    final session = LocalSession(
      gameRegistry['hearts']!,
      players: 4,
      level: BotLevel.normal,
      playerName: 'Me',
      botDelay: const Duration(milliseconds: 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: TableScreen(
          session: session,
          title: 'Hearts',
          game: gameInfo('hearts'),
        ),
      ),
    );
    await tester.pump();
    final help = find.byKey(const ValueKey('guide'));
    expect(help, findsOneWidget);
    expect(
      find.descendant(of: find.byType(AppBar), matching: help),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });
}
