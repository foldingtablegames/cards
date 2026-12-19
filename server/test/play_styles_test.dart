import 'dart:convert';
import 'dart:io';

import 'package:ftg_core/ftg_core.dart';
import 'package:ftg_games/ftg_games.dart';
import 'package:ftg_server/ftg_server.dart';
import 'package:shelf/shelf.dart' as shelf;
import 'package:test/test.dart';

class _Client implements Client {
  @override
  void send(Map<String, Object?> message) {}
}

void main() {
  late Directory dir;
  final logs = <String>[];

  setUp(() {
    dir = Directory.systemTemp.createTempSync('ftg-styles');
    logs.clear();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('writes the default file on first start, for admins to edit', () {
    final f = File('${dir.path}/play-styles.conf');
    final src = PlayStyleSource(f, log: logs.add);
    expect(f.readAsStringSync(), defaultPlayStylesConf);
    expect(src.book.styles.keys, PlayStyleBook.builtIn.styles.keys);
    expect(logs.join('\n'), contains('Wrote the default play styles'));
  });

  test('reads edits again without a restart and logs problems', () {
    final f = File('${dir.path}/play-styles.conf');
    final src = PlayStyleSource(f, log: logs.add);
    f.writeAsStringSync('''
[style cautious]
name = Cautious
risk.risk_tolerance = 0.1
betting.aggression = nine
''');
    // Make sure the file looks changed even on coarse file systems.
    f.setLastModifiedSync(DateTime.now().add(const Duration(seconds: 5)));
    final book = src.book;
    expect(book.styles.keys, ['cautious']);
    expect(book.styles['cautious']!.riskTolerance, 0.1);
    expect(logs.join('\n'), contains('needs a number'));
  });

  test('a missing file falls back to the built-in styles', () {
    final f = File('${dir.path}/play-styles.conf');
    final src = PlayStyleSource(f, log: logs.add);
    f.deleteSync();
    expect(src.book.styles.keys, PlayStyleBook.builtIn.styles.keys);
  });

  test('poker tables take their styles from the file when they start', () {
    final f = File('${dir.path}/play-styles.conf')
      ..writeAsStringSync('[style only]\nname = Only\n');
    final lobby = Lobby(
      Store(),
      startTicker: false,
      playStyles: PlayStyleSource(f),
    );
    addTearDown(lobby.close);
    final s = lobby.connect(_Client());
    lobby.handle(s, {'t': 'hello', 'clientId': 'a'});
    lobby.handle(s, {'t': 'create', 'game': 'texas-holdem', 'players': 3});
    lobby.handle(s, {'t': 'start'});
    final room = s.room!;
    expect(room.styles!.forSeat(1).id, 'only');
    final bot = room.def.botFor(BotLevel.normal, 1, styles: room.styles);
    expect((bot as TexasHoldemBot).style!.name, 'Only');
  });

  test('other games get no styles', () {
    final lobby = Lobby(Store(), startTicker: false);
    addTearDown(lobby.close);
    final s = lobby.connect(_Client());
    lobby.handle(s, {'t': 'hello', 'clientId': 'b'});
    lobby.handle(s, {'t': 'create', 'game': 'hearts'});
    lobby.handle(s, {'t': 'start'});
    expect(s.room!.styles, isNull);
  });

  test('the API lists the styles for the app', () async {
    final lobby = Lobby(Store(), startTicker: false);
    addTearDown(lobby.close);
    final res = await buildHandler(lobby)(
      shelf.Request('GET', Uri.parse('http://localhost/api/play-styles')),
    );
    expect(res.statusCode, 200);
    final body = jsonDecode(await res.readAsString()) as Map<String, Object?>;
    expect(body['rotation'], PlayStyleBook.builtIn.rotation);
    final styles = [
      for (final j in body['styles'] as List)
        PlayStyle.fromJson(j as Map<String, Object?>),
    ];
    expect(styles, PlayStyleBook.builtIn.styles.values.toList());
  });
}
