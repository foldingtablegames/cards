import 'dart:io';

import 'package:ftg_games/ftg_games.dart';

/// The server's play styles for computer players in poker games (#96), read
/// from a `.conf` file administrators can edit.
///
/// The file is `DATA_DIR/play-styles.conf` unless `FTG_PLAY_STYLES` names
/// another. If it does not exist, the built-in styles are written there the
/// first time, so there is always a file to edit. The file is read again
/// when it changes, so edits apply to the next game without a restart;
/// problems are logged and the rest of the file still works.
class PlayStyleSource {
  final File? file;
  final void Function(String line) log;
  PlayStyleBook _book = PlayStyleBook.builtIn;
  DateTime? _readAt;

  /// Built-in styles only, with no file (tests, or no data folder).
  PlayStyleSource.builtIn() : file = null, log = _ignore;

  PlayStyleSource(File this.file, {this.log = _ignore, bool create = true}) {
    if (create && !file!.existsSync()) {
      try {
        file!.parent.createSync(recursive: true);
        file!.writeAsStringSync(defaultPlayStylesConf);
        log('Wrote the default play styles to ${file!.path}');
      } on FileSystemException catch (e) {
        log(
          'Could not write ${file!.path} (${e.message}); using built-in play styles.',
        );
      }
    }
    book;
  }

  static void _ignore(String _) {}

  /// The current styles, read again if the file has changed.
  PlayStyleBook get book {
    final f = file;
    if (f == null) return _book;
    try {
      if (!f.existsSync()) {
        if (_readAt != null) {
          log('${f.path} is gone; using built-in play styles.');
          _readAt = null;
        }
        return _book = PlayStyleBook.builtIn;
      }
      final modified = f.lastModifiedSync();
      if (_readAt != null && modified == _readAt) return _book;
      _readAt = modified;
      _book = PlayStyleBook.parse(f.readAsStringSync());
      for (final w in _book.warnings) {
        log('${f.path}: $w');
      }
      log('Loaded ${_book.styles.length} play styles from ${f.path}');
    } on FileSystemException catch (e) {
      log(
        'Could not read ${f.path} (${e.message}); keeping the last play styles.',
      );
    }
    return _book;
  }
}
