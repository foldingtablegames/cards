import 'dart:io';

import 'package:ftg_server/ftg_server.dart';
import 'package:test/test.dart';

void main() {
  group('legacyEnvironment', () {
    test('copies CARDHOUSE_* to unset FTG_* names and warns once each', () {
      final warnings = <String>[];
      final env = legacyEnvironment({
        'CARDHOUSE_RP_ID': 'old.example.org',
        'CARDHOUSE_SECRET': 's3cret',
        'PORT': '8081',
      }, warn: warnings.add);
      expect(env['FTG_RP_ID'], 'old.example.org');
      expect(env['FTG_SECRET'], 's3cret');
      expect(env['PORT'], '8081');
      expect(warnings, hasLength(2));
      expect(warnings.first, contains('CARDHOUSE_RP_ID'));
      expect(warnings.first, contains('FTG_RP_ID'));
    });

    test('keeps a set FTG_* name over the old one', () {
      final warnings = <String>[];
      final env = legacyEnvironment({
        'CARDHOUSE_RP_ID': 'old.example.org',
        'FTG_RP_ID': 'new.example.org',
      }, warn: warnings.add);
      expect(env['FTG_RP_ID'], 'new.example.org');
      expect(warnings, isEmpty);
    });

    test('treats an empty FTG_* name as unset', () {
      final env = legacyEnvironment({
        'CARDHOUSE_APP_URL': 'https://old.example.org',
        'FTG_APP_URL': '',
      });
      expect(env['FTG_APP_URL'], 'https://old.example.org');
    });
  });

  group('legacyDataFile', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('ftg_legacy_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('copies an old cardhouse.json and keeps it as a backup', () {
      File('${dir.path}/cardhouse.json').writeAsStringSync('{"old":true}');
      final logs = <String>[];
      final f = legacyDataFile(dir.path, log: logs.add);
      expect(f.path, endsWith('ftg.json'));
      expect(f.readAsStringSync(), '{"old":true}');
      expect(File('${dir.path}/cardhouse.json').existsSync(), isTrue);
      expect(logs, hasLength(1));
    });

    test('leaves an existing ftg.json alone', () {
      File('${dir.path}/cardhouse.json').writeAsStringSync('{"old":true}');
      File('${dir.path}/ftg.json').writeAsStringSync('{"new":true}');
      final f = legacyDataFile(dir.path);
      expect(f.readAsStringSync(), '{"new":true}');
    });

    test('returns ftg.json when neither file exists', () {
      final f = legacyDataFile(dir.path);
      expect(f.path, endsWith('ftg.json'));
      expect(f.existsSync(), isFalse);
    });
  });
}
