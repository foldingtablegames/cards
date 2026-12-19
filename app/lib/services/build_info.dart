import 'package:flutter/foundation.dart';

/// Which build of Folding Table this is.
///
/// The release image sets these at build time (see the Dockerfile):
/// `--dart-define=FTG_VERSION=0.2.1` from the VERSION file,
/// `FTG_BUILD=v0.2.1-rc2` from the release-candidate tag that built it, and
/// `FTG_COMMIT` from its commit. A plain `flutter run` sets none of them.
abstract final class BuildInfo {
  static const version = String.fromEnvironment('FTG_VERSION');
  static const build = String.fromEnvironment('FTG_BUILD');
  static const commit = String.fromEnvironment('FTG_COMMIT');

  /// "v0.2.1", or "Development build" when no version was set.
  static String get versionLabel =>
      version.isEmpty ? 'Development build' : 'v$version';

  /// The candidate tag (or the version) plus a short commit, for the corner
  /// label and the About screen.
  static String get buildLabel {
    final name = build.isNotEmpty ? build : versionLabel;
    final sha = commit.length > 7 ? commit.substring(0, 7) : commit;
    return sha.isEmpty ? name : '$name ($sha)';
  }

  /// True for development, beta and release-candidate copies, which show
  /// the version in a corner (#84). Production runs the very image that was
  /// tested as a candidate, so this is decided by where the app runs, not
  /// by how it was built: a debug or profile build, no version set, or a
  /// host that is local or starts with `rc.` (rc.foldingtable.cards).
  static bool get isPreRelease => preReleaseFor(
    host: Uri.base.host,
    releaseMode: kReleaseMode,
    version: version,
  );

  @visibleForTesting
  static bool preReleaseFor({
    required String host,
    required bool releaseMode,
    required String version,
  }) {
    if (!releaseMode || version.isEmpty) return true;
    final h = host.toLowerCase();
    return h == 'localhost' ||
        h == '127.0.0.1' ||
        h.startsWith('rc.') ||
        h.startsWith('beta.') ||
        h.startsWith('dev.') ||
        h.startsWith('staging.');
  }
}
