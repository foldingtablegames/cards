import 'dart:io';

/// Carries settings and data over from the project's old working title,
/// "cardhouse". Remove in v0.3.0, once servers have moved to the new names.

/// The environment with each `CARDHOUSE_*` variable copied to its `FTG_*`
/// name when that name is unset or empty, calling [warn] once for each one
/// copied so the server's owner knows to rename it.
Map<String, String> legacyEnvironment(
  Map<String, String> env, {
  void Function(String message)? warn,
}) {
  const oldPrefix = 'CARDHOUSE_';
  const newPrefix = 'FTG_';
  final result = Map<String, String>.of(env);
  final oldNames = env.keys.where((k) => k.startsWith(oldPrefix)).toList()
    ..sort();
  for (final oldName in oldNames) {
    final newName = newPrefix + oldName.substring(oldPrefix.length);
    final current = env[newName];
    if (current != null && current.isNotEmpty) continue;
    result[newName] = env[oldName]!;
    warn?.call(
      'Warning: $oldName is deprecated and will stop working in v0.3.0; '
      'rename it to $newName.',
    );
  }
  return result;
}

/// The data file in [dataDir]: `ftg.json`. When only the old `cardhouse.json`
/// is there, it is copied to `ftg.json` first (the old file stays as a
/// backup) and [log] is told.
File legacyDataFile(String dataDir, {void Function(String message)? log}) {
  final file = File('$dataDir/ftg.json');
  final old = File('$dataDir/cardhouse.json');
  if (!file.existsSync() && old.existsSync()) {
    old.copySync(file.path);
    log?.call(
      'Copied ${old.path} to ${file.path}; the old file is kept as a backup '
      'and is no longer read.',
    );
  }
  return file;
}
