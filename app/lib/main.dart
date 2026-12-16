import 'package:material_ui/material_ui.dart' hide Card;

import 'services/profile.dart';
import 'theme/game_theme.dart';
import 'theme/theme_settings.dart';
import 'ui/brand.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await profile.load();
  await themeSettings.load();
  runApp(FoldingTableApp(inviteCode: Uri.base.queryParameters['room']));
}

class FoldingTableApp extends StatelessWidget {
  final String? inviteCode;
  const FoldingTableApp({super.key, this.inviteCode});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Folding Table',
    debugShowCheckedModeBanner: false,
    theme: brandTheme(),
    // The deck, table and avatars the player picked, for every screen.
    builder: (context, child) => ListenableBuilder(
      listenable: themeSettings,
      builder: (context, _) =>
          GameTheme(data: themeSettings.data, child: child!),
    ),
    home: HomeScreen(inviteCode: inviteCode),
  );
}
