import 'package:material_ui/material_ui.dart' hide Card;

import 'services/profile.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await profile.load();
  runApp(FoldingTableApp(inviteCode: Uri.base.queryParameters['room']));
}

class FoldingTableApp extends StatelessWidget {
  final String? inviteCode;
  const FoldingTableApp({super.key, this.inviteCode});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Folding Table',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E5E3A)),
      useMaterial3: true,
    ),
    home: HomeScreen(inviteCode: inviteCode),
  );
}
