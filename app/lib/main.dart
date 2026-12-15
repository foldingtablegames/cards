import 'package:material_ui/material_ui.dart' hide Card;

import 'services/profile.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await profile.load();
  runApp(CardhouseApp(inviteCode: Uri.base.queryParameters['room']));
}

class CardhouseApp extends StatelessWidget {
  final String? inviteCode;
  const CardhouseApp({super.key, this.inviteCode});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Cardhouse',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E5E3A)),
      useMaterial3: true,
    ),
    home: HomeScreen(inviteCode: inviteCode),
  );
}
