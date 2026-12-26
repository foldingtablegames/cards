import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/ui/blackjack_house_rules.dart';
import 'package:ftg/ui/game_screen.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:shared_preferences/shared_preferences.dart';

/// Blackjack's house rules on its game page: decks and shuffling (#49).
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('picking six decks and the cut card shows and saves them', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: GameScreen(game: gameInfo('blackjack'))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Standard rules'), findsOneWidget);
    await tester.tap(find.byKey(const Key('houseRules')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('bjDecks')),
        matching: find.text('6'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('bjShuffle-cutCard')));
    await tester.tap(find.byKey(const ValueKey('bjShuffle-cutCard')));
    await tester.pumpAndSettle();
    expect(find.text('6 decks, shuffled at the cut card'), findsOneWidget);
    expect(await loadBlackjackRules(), {'decks': 6, 'shuffle': 'cutCard'});
  });

  test('unreadable saved rules fall back to standard', () async {
    SharedPreferences.setMockInitialValues({
      'ftg.blackjackRules': '{"decks": 3}',
    });
    expect(await loadBlackjackRules(), isEmpty);
  });
}
