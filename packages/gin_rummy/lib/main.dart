import 'package:material_ui/material_ui.dart' hide Card;

import 'ui/new_game_screen.dart';

void main() => runApp(const GinRummyApp());

class GinRummyApp extends StatelessWidget {
  const GinRummyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Gin Rummy',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E5E3A)),
      useMaterial3: true,
    ),
    home: const NewGameScreen(),
  );
}
