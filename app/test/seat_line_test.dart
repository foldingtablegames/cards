import 'package:flutter_test/flutter_test.dart';
import 'package:ftg/session/local_session.dart';
import 'package:ftg/ui/table_screen.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// Games give a seat's details as multiple lines and some lines are empty:
/// Bridge and Pinochle before you have bid (#45), Cribbage when you aren't
/// the dealer. The line under the buttons must not show the empty lines as
/// doubled or trailing separator dots.
void main() {
  SeatView seat(String detail) =>
      SeatView(seat: 0, name: 'Me', handCount: 5, detail: detail);

  testWidgets('Pinochle at the start: no doubled dot before the score', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = LocalSession(
      gameRegistry['pinochle']!,
      players: 4,
      level: BotLevel.normal,
      playerName: 'Me',
      botDelay: const Duration(seconds: 1),
    );
    await tester.pumpWidget(
      MaterialApp(home: TableScreen(session: session, title: 'Pinochle')),
    );
    final me = tester
        .widgetList<Text>(
          find.byWidgetPredicate(
            (w) => w is Text && (w.data ?? '').startsWith('Me · '),
          ),
        )
        .first;
    expect(me.data, 'Me · Score 0');
  });

  test('an empty first detail line is dropped', () {
    // Bridge/Pinochle before the auction gives you a role: "\nScore 80".
    expect(seatLine(seat('\nScore 80')), 'Me · Score 80');
  });

  test('an empty last detail line is dropped', () {
    // Cribbage when you aren't the dealer: "0 pts (team)\n".
    expect(seatLine(seat('0 pts (team)\n')), 'Me · 0 pts (team)');
  });

  test('an all-empty detail leaves only the name', () {
    expect(seatLine(seat('\n')), 'Me');
  });

  test('normal detail lines are still joined', () {
    expect(seatLine(seat('Bid 4\nScore 10')), 'Me · Bid 4 · Score 10');
  });
}
