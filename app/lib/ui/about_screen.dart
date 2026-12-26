import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:url_launcher/url_launcher.dart';

import '../services/build_info.dart';
import '../services/server.dart';
import 'brand.dart';
import 'privacy.dart';

const _site = 'https://foldingtable.games';
const _cardsRepo = 'https://github.com/foldingtablegames/cards';

/// Version, server and links in one place (#83).
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

void openAbout(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const AboutScreen()));

class _AboutScreenState extends State<AboutScreen> {
  /// What the server's health check said, or null while it loads.
  late final Future<Map<String, Object?>> _health = _loadHealth();

  static Future<Map<String, Object?>> _loadHealth() async {
    final res = await http
        .get(ServerConfig.api('health'))
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return (jsonDecode(res.body) as Map).cast<String, Object?>();
  }

  Widget _heading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 4),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _fact(String label, String value, {Key? key}) => ListTile(
    key: key,
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: Text(label),
    subtitle: SelectableText(value),
  );

  Widget _link(IconData icon, String label, String url) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(label),
    trailing: const Icon(Icons.open_in_new, size: 18),
    onTap: () => launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    ),
  );

  Widget _server(BuildContext context) => FutureBuilder(
    future: _health,
    builder: (context, snap) {
      final String status;
      if (snap.hasError) {
        status = ServerConfig.onlineAvailable
            ? "Couldn't reach the server"
            : 'No server on this site (online play is off)';
      } else if (!snap.hasData) {
        status = 'Checking…';
      } else {
        final data = snap.data!;
        final rooms = data['rooms'];
        status = [
          data['ok'] == true ? 'Online' : 'Not ready',
          if (rooms is int) '$rooms open ${rooms == 1 ? 'table' : 'tables'}',
        ].join(' · ');
      }
      final h = snap.data;
      final version = h?['version'] as String?;
      final build = h?['build'] as String?;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fact('Address', ServerConfig.http.toString()),
          _fact('Status', status, key: const ValueKey('serverStatus')),
          if (version != null && version.isNotEmpty)
            _fact(
              'Server version',
              [
                'v$version',
                if (build != null && build.isNotEmpty && build != 'v$version')
                  build,
              ].join(' · '),
            ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: BrandScheme.of(context).graphite);
    return Scaffold(
      appBar: AppBar(title: const Text('About Folding Table')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
              children: [
                Row(
                  children: [
                    const FoldingTableMark(width: 48),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Folding Table', style: display(26)),
                          const SizedBox(height: 6),
                          Text(
                            'Classic card games, alone or with friends.',
                            style: small,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                _heading(context, 'This version'),
                _fact(
                  'Version',
                  BuildInfo.versionLabel,
                  key: const ValueKey('appVersion'),
                ),
                if (BuildInfo.build.isNotEmpty || BuildInfo.commit.isNotEmpty)
                  _fact('Build', BuildInfo.buildLabel),
                _heading(context, 'Server'),
                _server(context),
                _heading(context, 'Learn and play'),
                _link(Icons.menu_book_outlined, 'Game rules', '$_site/games/'),
                _link(Icons.school_outlined, 'Player guide', '$_site/guide/'),
                _heading(context, 'Build and contribute'),
                _link(
                  Icons.description_outlined,
                  'Developer docs',
                  '$_site/developers/',
                ),
                _link(
                  Icons.dns_outlined,
                  'Host your own server',
                  '$_site/developers/self-hosting.html',
                ),
                _link(Icons.code, 'Source code', _cardsRepo),
                _link(
                  Icons.web_outlined,
                  'Website source',
                  'https://github.com/foldingtablegames/.github/tree/main/site',
                ),
                _link(
                  Icons.bug_report_outlined,
                  'Report a problem',
                  '$_cardsRepo/issues',
                ),
                _heading(context, 'Credits and legal'),
                _link(Icons.favorite_outline, 'Credits', '$_site/credits.html'),
                _link(
                  Icons.gavel_outlined,
                  'License (GNU GPL v3 or later)',
                  '$_site/license.html',
                ),
                _link(
                  Icons.lock_outline,
                  'Privacy policy',
                  '$_site/privacy.html',
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.article_outlined),
                  title: const Text('Open-source licenses'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'Folding Table',
                    applicationVersion: BuildInfo.buildLabel,
                    applicationIcon: const FoldingTableMark(width: 48),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Free software under the GNU GPL v3 or later. $privacyPromise '
                  'Built with Flutter, Dart and many open-source packages. '
                  'Thank you to their developers!',
                  style: small,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
