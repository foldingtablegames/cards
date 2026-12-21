import 'package:ftg_ui/ftg_ui.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import 'services/presence.dart';
import 'services/profile.dart';
import 'ui/brand.dart';
import 'ui/home_screen.dart';
import 'ui/orientation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await profile.load();
  await themeSettings.load();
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
  Widget build(BuildContext context) => MaterialApp(
    title: 'Folding Table',
    debugShowCheckedModeBanner: false,
    theme: brandTheme(),
    // The deck, table and avatars the player picked, for every screen.
    // Phones stay upright (see PhoneOrientation).
    builder: (context, child) => PhoneOrientation(
      child: ListenableBuilder(
        listenable: themeSettings,
        builder: (context, _) =>
            GameTheme(data: themeSettings.data, child: child!),
      ),
    ),
    home: HomeScreen(
      inviteCode: inviteCode,
      linkCode: linkCode,
      signInTicket: signInTicket,
    ),
  );
}
