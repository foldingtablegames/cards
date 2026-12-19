import 'package:flutter/foundation.dart';

/// True on development and release-candidate copies of the app, which show
/// tools players never see, such as the play style editor (#96).
///
/// Production runs the very image that was tested as a candidate, so this
/// is decided by where the app runs, not how it was built: a debug or
/// profile build, or a page on a local, `rc.`, `beta.`, `dev.` or
/// `staging.` host.
bool get isDevelopmentBuild =>
    developmentBuildFor(host: Uri.base.host, releaseMode: kReleaseMode);

@visibleForTesting
bool developmentBuildFor({required String host, required bool releaseMode}) {
  if (!releaseMode) return true;
  final h = host.toLowerCase();
  return h == 'localhost' ||
      h == '127.0.0.1' ||
      h.startsWith('rc.') ||
      h.startsWith('beta.') ||
      h.startsWith('dev.') ||
      h.startsWith('staging.');
}
