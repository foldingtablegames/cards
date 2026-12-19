import 'dart:io';

import 'dart:math';

import 'package:cardhouse_server/cardhouse_server.dart';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import 'package:shelf/shelf_io.dart' as io;

/// Starts the Folding Table server.
///
/// Environment:
///   PORT      port to listen on (default 8080)
///   DATA_DIR  where usernames, ratings and high scores are saved (default ./data)
///   WEB_ROOT  optional folder with the built web app to serve as well
///
/// Optional accounts (all optional, see plans/accounts.md):
///   CARDHOUSE_RP_ID    passkey domain, e.g. foldingtable.cards (default: the
///                      domain of the page that asks)
///   CARDHOUSE_APP_URL  address of the web app, used in emailed sign-in links
///   CARDHOUSE_SECRET   secret for hashing recovery emails (default: a random
///                      one kept in DATA_DIR/secret.key)
///   CARDHOUSE_SMTP_HOST, CARDHOUSE_SMTP_PORT (587), CARDHOUSE_SMTP_USER,
///   CARDHOUSE_SMTP_PASS, CARDHOUSE_SMTP_FROM (sender address)
///                      SMTP for recovery emails; email sign-in is off
///                      unless CARDHOUSE_SMTP_HOST and CARDHOUSE_APP_URL are set
Future<void> main() async {
  final env = Platform.environment;
  final port = int.tryParse(env['PORT'] ?? '') ?? 8080;
  final dataDir = env['DATA_DIR'] ?? 'data';
  final store = Store(
    file: File('$dataDir/cardhouse.json'),
    secret: _secret(dataDir, env['CARDHOUSE_SECRET']),
  );
  final lobby = Lobby(store);
  final appUrl = env['CARDHOUSE_APP_URL'];
  final server = await io.serve(
    buildHandler(
      lobby,
      webRoot: env['WEB_ROOT'],
      accounts: AccountConfig(
        rpId: env['CARDHOUSE_RP_ID'],
        appUrl: appUrl == null || appUrl.isEmpty ? null : Uri.parse(appUrl),
        sendMail: _mailer(env),
      ),
    ),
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

/// The secret for keyed hashes: from the environment, or made once and kept
/// next to the data (but not inside the data file).
List<int> _secret(String dataDir, String? fromEnv) {
  if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv.codeUnits;
  final f = File('$dataDir/secret.key');
  if (f.existsSync()) return f.readAsBytesSync();
  final r = Random.secure();
  final bytes = List.generate(32, (_) => r.nextInt(256));
  f.parent.createSync(recursive: true);
  f.writeAsBytesSync(bytes);
  return bytes;
}

SendMail? _mailer(Map<String, String> env) {
  final host = env['CARDHOUSE_SMTP_HOST'];
  if (host == null || host.isEmpty) return null;
  final port = int.tryParse(env['CARDHOUSE_SMTP_PORT'] ?? '') ?? 587;
  final smtp = SmtpServer(
    host,
    port: port,
    ssl: port == 465,
    username: env['CARDHOUSE_SMTP_USER'],
    password: env['CARDHOUSE_SMTP_PASS'],
  );
  final from = Address(
    env['CARDHOUSE_SMTP_FROM'] ?? 'no-reply@$host',
    'Folding Table',
  );
  return (to, subject, body) async {
    await send(
      Message()
        ..from = from
        ..recipients.add(to)
        ..subject = subject
        ..text = body,
      smtp,
    );
  };
}
