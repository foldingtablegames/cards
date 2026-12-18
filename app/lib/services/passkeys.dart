/// Passkeys and a few browser helpers for the optional account.
///
/// On the web this goes through `web/passkeys.js`. Other platforms get a
/// stub until the mobile apps add native passkey support; device linking and
/// recovery codes work everywhere.
library;

export 'passkeys_stub.dart' if (dart.library.js_interop) 'passkeys_web.dart';
