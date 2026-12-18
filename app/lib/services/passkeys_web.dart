import 'dart:js_interop';

@JS('foldingTablePasskeys')
external _Bridge? get _bridge;

extension type _Bridge(JSObject _) implements JSObject {
  external bool supported();
  external JSPromise<JSString> create(JSString json);
  external JSPromise<JSString> get(JSString json);
  external void download(JSString name, JSString text);
  external JSString label();
}

/// Passkeys through the browser's WebAuthn API (see `web/passkeys.js`).
class Passkeys {
  static bool get supported => _bridge?.supported() ?? false;

  /// Returns the credential as JSON, or `{"error": ...}`.
  static Future<String> create(String optionsJson) async {
    final b = _bridge;
    if (b == null) return '{"error":"NotSupportedError"}';
    return (await b.create(optionsJson.toJS).toDart).toDart;
  }

  static Future<String> get(String optionsJson) async {
    final b = _bridge;
    if (b == null) return '{"error":"NotSupportedError"}';
    return (await b.get(optionsJson.toJS).toDart).toDart;
  }

  /// Saves [text] as a file. Returns false where that isn't possible.
  static bool download(String name, String text) {
    final b = _bridge;
    if (b == null) return false;
    b.download(name.toJS, text.toJS);
    return true;
  }

  static String get deviceLabel => _bridge?.label().toDart ?? 'Web browser';
}
