import 'dart:io';

import 'package:cardhouse_server/cardhouse_server.dart';
import 'package:shelf/shelf_io.dart' as io;

/// Starts the Folding Table server.
///
/// Environment:
///   PORT      port to listen on (default 8080)
///   DATA_DIR  where usernames, ratings and high scores are saved (default ./data)
///   WEB_ROOT  optional folder with the built web app to serve as well
Future<void> main() async {
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final dataDir = Platform.environment['DATA_DIR'] ?? 'data';
  final store = Store(file: File('$dataDir/cardhouse.json'));
  final lobby = Lobby(store);
  final server = await io.serve(
    buildHandler(lobby, webRoot: Platform.environment['WEB_ROOT']),
    InternetAddress.anyIPv4,
    port,
  );
  stdout.writeln(
    'Folding Table server on http://${server.address.host}:${server.port}',
  );
  ProcessSignal.sigint.watch().listen((_) {
    store.save();
    exit(0);
  });
  if (!Platform.isWindows) {
    ProcessSignal.sigterm.watch().listen((_) {
      store.save();
      exit(0);
    });
  }
}
