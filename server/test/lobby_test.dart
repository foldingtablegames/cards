import 'dart:async';
import 'dart:math';

import 'package:cardhouse_core/cardhouse_core.dart';
import 'package:cardhouse_games/cardhouse_games.dart';
import 'package:cardhouse_server/cardhouse_server.dart';
import 'package:test/test.dart';

class FakeClient implements Client {
  final List<Map<String, Object?>> inbox = [];
  @override
  void send(Map<String, Object?> message) => inbox.add(message);

  Map<String, Object?> last(String type) =>
      inbox.lastWhere((m) => m['t'] == type);
  bool has(String type) => inbox.any((m) => m['t'] == type);
}

void main() {
  late Store store;
  late Lobby lobby;

  setUp(() {
    store = Store();
    lobby = Lobby(store, botDelay: Duration.zero, startTicker: false);
  });
  tearDown(() => lobby.close());

  (Session, FakeClient) connect([String? name, String? token]) {
    final c = FakeClient();
    final s = lobby.connect(c);
    lobby.handle(s, {
      't': 'hello',
      'clientId': 'client-${c.hashCode}',
      'name': ?name,
      'token': ?token,
    });
    return (s, c);
  }

  /// Plays every human seat with a random bot until the game ends.
  Future<void> playToEnd(List<(Session, FakeClient)> players) async {
    final rng = Random(1);
    for (var i = 0; i < 20000; i++) {
      await Future<void>.delayed(Duration.zero);
      final room = players.first.$1.room!;
      if (room.game!.isOver) return;
      var moved = false;
      for (final (s, _) in players) {
        final seat = room.seatOf(s)!;
        if (room.game!.awaiting.contains(seat)) {
          final view = room.game!.view(seat);
          lobby.handle(s, {
            't': 'move',
            'id': const RandomBot().choose(view, rng),
          });
          moved = true;
          break;
        }
      }
      if (!moved) await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    fail('Game did not finish');
  }

  test('usernames are unique and need their token', () {
    final token = store.claim('Steve');
    expect(() => store.claim('steve'), throwsA(isA<NameTaken>()));
    expect(() => store.claim('x'), throwsA(isA<BadName>()));
    expect(store.verify('STEVE', token), isNotNull);
    expect(store.verify('Steve', 'nope'), isNull);
  });

  test('host a room, a friend joins by code, bots fill the rest', () async {
    final (host, hc) = connect();
    lobby.handle(host, {'t': 'create', 'game': 'hearts'});
    final code = hc.last('room')['code'] as String;
    final (friend, fc) = connect();
    lobby.handle(friend, {'t': 'join', 'code': code.toLowerCase()});
    expect(fc.last('room')['you'], 1);
    lobby.handle(friend, {'t': 'start'});
    expect(fc.last('error')['message'], contains('host'));
    lobby.handle(host, {'t': 'start'});
    expect(hc.has('view'), isTrue);
    final seats = hc.last('room')['seats'] as List;
    expect(seats.where((s) => (s as Map)['bot'] == true), hasLength(2));
    await playToEnd([(host, hc), (friend, fc)]);
    expect(hc.has('result'), isTrue);
  });

  test('rated quick match updates both ratings', () async {
    final ta = store.claim('Alice'), tb = store.claim('Bob');
    final a = connect('Alice', ta), b = connect('Bob', tb);
    expect(a.$2.last('welcome')['named'], isTrue);
    lobby.handle(a.$1, {'t': 'queue', 'game': 'crazy-eights', 'players': 2});
    expect(a.$1.room, isNull);
    lobby.handle(b.$1, {'t': 'queue', 'game': 'crazy-eights', 'players': 2});
    expect(a.$1.room, same(b.$1.room));
    expect(a.$1.room!.rated, isTrue);
    await playToEnd([a, b]);
    final result = a.$2.last('result');
    final changes = result['changes'] as List;
    expect(changes, hasLength(2));
    final board = store.leaderboard('crazy-eights');
    expect(board, hasLength(2));
    final winner = (result['placements'] as List).indexOf(0);
    expect(board.first.$1, winner == 0 ? 'Alice' : 'Bob');
  });

  test('a reconnecting player gets their seat back', () {
    final c1 = FakeClient();
    final s1 = lobby.connect(c1);
    lobby.handle(s1, {'t': 'hello', 'clientId': 'same-browser-1'});
    lobby.handle(s1, {'t': 'create', 'game': 'go-fish', 'players': 2});
    lobby.handle(s1, {'t': 'start'});
    final room = s1.room!;
    lobby.disconnect(s1);
    final c2 = FakeClient();
    final s2 = lobby.connect(c2);
    lobby.handle(s2, {'t': 'hello', 'clientId': 'same-browser-1'});
    expect(room.seatOf(s2), 0);
    expect(c2.has('view'), isTrue);
  });

  test('ratings: team games move partners together', () {
    final r = Ratings(store);
    final changes = r.record(
      'spades',
      ['A', 'B', 'C', 'D'],
      [0, 1, 0, 1],
      teams: [0, 1, 0, 1],
    );
    expect(changes, hasLength(4));
    final byName = {for (final c in changes) c.name: c.after};
    expect(byName['A'], byName['C']);
    expect(byName['A']!, greaterThan(byName['B']!));
  });

  test('ratings: games with fewer than two rated players do not count', () {
    expect(
      Ratings(store).record('hearts', ['A', null, null, null], [0, 1, 2, 3]),
      isEmpty,
    );
  });

  test('hosted Gin Rummy tables keep the host\'s house rules', () async {
    final (host, hc) = connect();
    lobby.handle(host, {
      't': 'create',
      'game': 'gin-rummy',
      'options': {'straightGin': true, 'targetScore': 50},
    });
    final room = hc.last('room');
    expect((room['options'] as Map)['straightGin'], isTrue);
    lobby.handle(host, {'t': 'start'});
    final game = host.room!.game! as GinRummy;
    expect(game.rules.straightGin, isTrue);
    expect(game.rules.targetScore, 50);
    await playToEnd([(host, hc)]);

    // Rated tables play standard rules whatever the host sends.
    final (other, oc) = connect();
    lobby.handle(other, {
      't': 'create',
      'game': 'gin-rummy',
      'rated': true,
      'options': {'straightGin': true},
    });
    expect(oc.last('room').containsKey('options'), isFalse);

    // Options that don't parse are refused up front.
    final (bad, bc) = connect();
    lobby.handle(bad, {
      't': 'create',
      'game': 'gin-rummy',
      'options': {'knockLimit': 'lots'},
    });
    expect(bc.has('error'), isTrue);
    expect(bad.room, isNull);
  });
}
