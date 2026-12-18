/// Passkeys aren't wired up outside the web app yet.
class Passkeys {
  static bool get supported => false;

  /// Returns the credential as JSON, or `{"error": ...}`.
  static Future<String> create(String optionsJson) async =>
      '{"error":"NotSupportedError"}';

  static Future<String> get(String optionsJson) async =>
      '{"error":"NotSupportedError"}';

  /// Saves [text] as a file. Returns false where that isn't possible.
  static bool download(String name, String text) => false;

  static String get deviceLabel => 'Folding Table app';
}
