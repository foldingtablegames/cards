import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:url_launcher/url_launcher.dart';

import 'brand.dart';

/// The full privacy policy, on the Folding Table Games website.
final privacyUrl = Uri.parse('https://foldingtable.games/privacy.html');

/// The promise, in one place, so every screen says the same thing.
const privacyPromise =
    'No account or personal details are needed to play. Account details '
    'are never shared with or sold to anyone.';

Future<void> openPrivacyPolicy() =>
    launchUrl(privacyUrl, mode: LaunchMode.externalApplication);

/// A short privacy line with a link to the policy.
class PrivacyNote extends StatelessWidget {
  final String text;
  final TextAlign align;
  const PrivacyNote({
    super.key,
    this.text = privacyPromise,
    this.align = TextAlign.start,
  });

  @override
  Widget build(BuildContext context) {
    final b = BrandScheme.of(context);
    final style = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: b.graphite);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: '$text '),
          TextSpan(
            text: 'Privacy policy',
            style: style?.copyWith(
              decoration: TextDecoration.underline,
              color: b.ink,
            ),
            recognizer: TapGestureRecognizer()..onTap = openPrivacyPolicy,
            semanticsLabel: 'Open the privacy policy',
          ),
        ],
      ),
      textAlign: align,
    );
  }
}

/// The policy in brief, for the About menu and the account screen.
Future<void> showPrivacySummary(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Your privacy'),
    content: const SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Point(
            'Play without signing up',
            'Every game works with no name, account, email or download.',
          ),
          _Point(
            'Never shared, never sold',
            'Account details are never shared with or sold to anyone. No ads, '
                'no trackers, no analytics.',
          ),
          _Point(
            'Only what the game needs',
            'A username, passkey public keys, ratings and scores. No email '
                'unless you add one for recovery, and then only a scrambled '
                'form of it.',
          ),
          _Point(
            'Yours to take or delete',
            'Download everything the server holds about you, or delete it all, '
                'from the account screen at any time.',
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: openPrivacyPolicy,
        child: const Text('Read the full policy'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Done'),
      ),
    ],
  ),
);

class _Point extends StatelessWidget {
  final String title;
  final String body;
  const _Point(this.title, this.body);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(body),
      ],
    ),
  );
}
