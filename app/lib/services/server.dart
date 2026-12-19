/// Where the Folding Table server lives.
///
/// Set at build time with `--dart-define=FTG_SERVER=https://example.com`.
/// When unset, the web build talks to the server it was loaded from, and
/// other builds use localhost for development. The old name,
/// `CARDHOUSE_SERVER`, still works until v0.3.0.
class ServerConfig {
  static const _configured = String.fromEnvironment(
    'FTG_SERVER',
    defaultValue: String.fromEnvironment('CARDHOUSE_SERVER'),
  );

  static Uri get http {
    if (_configured.isNotEmpty) return Uri.parse(_configured);
    final base = Uri.base;
    if (base.scheme.startsWith('http') && base.host != 'localhost') {
      return Uri(scheme: base.scheme, host: base.host, port: base.port);
    }
    return Uri.parse('http://localhost:8080');
  }

  static Uri get ws {
    final h = http;
    return h.replace(scheme: h.scheme == 'https' ? 'wss' : 'ws', path: '/ws');
  }

  static Uri api(String path, [Map<String, String>? query]) =>
      http.replace(path: '/api/$path', queryParameters: query);

  /// True when a server address was set at build time, so online features
  /// are expected to work. GitHub Pages alone has no server.
  static bool get configured => _configured.isNotEmpty;

  /// Online play needs a server. A static host such as GitHub Pages has
  /// none unless one was configured at build time.
  static bool get onlineAvailable =>
      configured || !Uri.base.host.endsWith('github.io');
}
