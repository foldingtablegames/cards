import 'package:cardhouse_server/cardhouse_server.dart';
import 'package:shelf/shelf.dart' as shelf;

import 'package:test/test.dart';

void main() {
  late Lobby lobby;

  setUp(() => lobby = Lobby(Store()));
  tearDown(() => lobby.close());

  test('a malformed POST body answers 400, not a 500', () async {
    final res = await buildHandler(lobby)(
      shelf.Request(
        'POST',
        Uri.parse('http://localhost/api/names'),
        headers: {'content-type': 'application/json'},
        body: '{',
      ),
    );
    expect(res.statusCode, 400);
  });

  test('the error middleware passes HijackException through', () {
    // shelf_web_socket hijacks upgrade requests; the error middleware must
    // let that control-flow exception reach the adapter.
    final pipeline = const shelf.Pipeline()
        .addMiddleware(errors())
        .addHandler((request) => throw shelf.HijackException());
    expect(
      () => pipeline(shelf.Request('GET', Uri.parse('ws://localhost/ws'))),
      throwsA(isA<shelf.HijackException>()),
    );
  });
}
