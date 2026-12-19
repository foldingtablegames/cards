import 'package:ftg_core/ftg_core.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:url_launcher/url_launcher.dart';

/// The website with the rules, the player guide and the developer docs.
const siteUrl = 'https://foldingtable.games';

/// The rules page for [game] on the website. The Solitaire games share one
/// page, named after their family.
Uri guideUrl(GameInfo game) =>
    Uri.parse('$siteUrl/games/${game.family ?? game.id}.html');

/// Opens [game]'s rules in a new tab (or the browser, outside the web), so
/// the game in progress stays where it is (#81, #82).
Future<void> openGuide(GameInfo game) => launchUrl(
  guideUrl(game),
  mode: LaunchMode.externalApplication,
  webOnlyWindowName: '_blank',
);

/// The `?` button in a running game's top bar (#81).
class GuideButton extends StatelessWidget {
  final GameInfo game;
  const GuideButton({super.key, required this.game});

  @override
  Widget build(BuildContext context) => IconButton(
    key: const ValueKey('guide'),
    tooltip: 'How to play ${game.name} (opens in a new tab)',
    icon: const Icon(Icons.help_outline),
    onPressed: () => openGuide(game),
  );
}
