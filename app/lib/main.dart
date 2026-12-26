import 'package:ftg_ui/ftg_ui.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import 'services/brightness.dart';
import 'services/build_info.dart';
import 'services/presence.dart';
import 'services/profile.dart';
import 'ui/brand.dart';
import 'ui/home_screen.dart';
import 'ui/orientation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await profile.load();
  await themeSettings.load();
  await brightnessSetting.load();
  presence.start();
  final q = Uri.base.queryParameters;
  runApp(
    FoldingTableApp(
      inviteCode: q['room'],
      linkCode: q['link'],
      signInTicket: q['signin'],
    ),
  );
}

class FoldingTableApp extends StatelessWidget {
  final String? inviteCode;

  /// Device-link code from a scanned QR code (`?link=CODE`).
  final String? linkCode;

  /// One-time sign-in ticket from a recovery email (`?signin=...`).
  final String? signInTicket;

  const FoldingTableApp({
    super.key,
    this.inviteCode,
    this.linkCode,
    this.signInTicket,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: brightnessSetting,
    builder: (context, _) => MaterialApp(
      title: 'Folding Table',
      debugShowCheckedModeBanner: false,
      theme: brandTheme(),
      darkTheme: brandTheme(dark: true),
      themeMode: brightnessSetting.mode,
      // The deck, table and avatars the player picked, for every screen.
      // Phones stay upright (see PhoneOrientation).
      builder: (context, child) => PhoneOrientation(
        child: ListenableBuilder(
          listenable: themeSettings,
          builder: (context, _) => GameTheme(
            data: themeSettings.data,
            child: BuildInfo.isPreRelease
                ? VersionBadge(child: child!)
                : child!,
          ),
        ),
      ),
      home: HomeScreen(
        inviteCode: inviteCode,
        linkCode: linkCode,
        signInTicket: signInTicket,
      ),
    ),
  );
}

/// A small version label in the bottom-left corner of development, beta and
/// release-candidate copies (#84). It never takes taps, so nothing under it
/// stops working.
class VersionBadge extends StatelessWidget {
  final Widget child;
  const VersionBadge({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      child,
      Positioned(
        left: 0,
        bottom: 0,
        child: IgnorePointer(
          child: SafeArea(
            top: false,
            right: false,
            child: Container(
              key: const ValueKey('versionBadge'),
              margin: const EdgeInsets.all(4),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              color: BrandColors.ink.withValues(alpha: 0.55),
              child: Text(
                BuildInfo.buildLabel,
                style: const TextStyle(
                  inherit: false,
                  fontFamily: textFont,
                  fontSize: 10,
                  height: 1.2,
                  color: BrandColors.paper,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
