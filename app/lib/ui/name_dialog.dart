import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import '../services/account_api.dart';
import '../services/passkeys.dart';
import '../services/profile.dart';
import 'account_screen.dart';
import 'form_dialog.dart';
import 'link_device.dart';
import 'privacy.dart';

/// The username button: pick a name (no account, no email), sign in on this
/// device, or, once named, open the account screen.
Future<void> showNameDialog(BuildContext context) {
  if (profile.named) return openAccount(context);
  return showDialog<void>(
    context: context,
    builder: (_) => const _NameDialog(),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _ctl = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await profile.claim(_ctl.text);
    if (!mounted) return;
    if (err == null) return Navigator.pop(context);
    setState(() {
      _busy = false;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Choose a username'),
    content: SizedBox(
      width: 360,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Optional. A name puts your high scores and skill rating on the '
            'leaderboards. It is saved in this browser: no account, email or '
            'password.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctl,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Username',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              showSignIn(context);
            },
            child: const Text('I already have a name'),
          ),
          const SizedBox(height: 8),
          const PrivacyNote(),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: const Text('Claim name'),
      ),
    ],
  );
}

/// Every way to bring an existing name to this device.
Future<void> showSignIn(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _SignInDialog());

class _SignInDialog extends StatefulWidget {
  const _SignInDialog();
  @override
  State<_SignInDialog> createState() => _SignInDialogState();
}

class _SignInDialogState extends State<_SignInDialog> {
  String? _error;
  bool _busy = false;
  bool _email = false;

  @override
  void initState() {
    super.initState();
    AccountApi.emailEnabled().then((on) {
      if (mounted) setState(() => _email = on);
    });
  }

  Future<void> _passkey() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AccountApi.signInWithPasskey();
      if (mounted) Navigator.pop(context);
    } on AccountError catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Sign in on this device'),
    content: SizedBox(
      width: 380,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (Passkeys.supported)
              _Option(
                icon: Icons.key_outlined,
                title: 'Use a passkey',
                subtitle:
                    'If your name has an account. Your phone or password '
                    'manager may ask for your fingerprint, face or PIN.',
                onTap: _busy ? null : _passkey,
              ),
            _Option(
              icon: Icons.qr_code_2,
              title: 'Code from another device',
              subtitle: 'From a phone or computer where you are signed in.',
              onTap: () async {
                Navigator.pop(context);
                await showLinkThisDevice(context);
              },
            ),
            _Option(
              icon: Icons.password,
              title: 'Recovery code',
              subtitle:
                  'The code you saved when you made your account, or '
                  'an older name:code recovery code.',
              onTap: () {
                Navigator.pop(context);
                showDialog<void>(
                  context: context,
                  builder: (_) => const _RecoveryDialog(),
                );
              },
            ),
            if (_email)
              _Option(
                icon: Icons.mail_outline,
                title: 'Email me a sign-in link',
                subtitle: 'Only if you added a recovery email to your account.',
                onTap: () {
                  Navigator.pop(context);
                  showDialog<void>(
                    context: context,
                    builder: (_) => const _EmailDialog(),
                  );
                },
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );
}

class _Option extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  const _Option({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(subtitle),
    onTap: onTap,
    enabled: onTap != null,
  );
}

class _RecoveryDialog extends StatefulWidget {
  const _RecoveryDialog();
  @override
  State<_RecoveryDialog> createState() => _RecoveryDialogState();
}

class _RecoveryDialogState extends State<_RecoveryDialog> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    // Older recovery codes are "name:token" in one piece.
    final legacy = _code.text.contains(':');
    if (legacy) {
      await profile.restore(_code.text);
      await AccountApi.summary().catchError((_) => <String, dynamic>{});
      if (mounted) Navigator.pop(context);
      return;
    }
    try {
      final fresh = await AccountApi.signInWithRecovery(_name.text, _code.text);
      if (!mounted) return;
      Navigator.pop(context);
      await showRecoveryCode(context, fresh, replaced: true);
    } on AccountError catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: const Text('Use a recovery code'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Username'),
        ),
        TextField(
          controller: _code,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: 'Recovery code',
            hintText: 'XXXXX-XXXXX-XXXXX-XXXXX',
            errorText: _error,
          ),
          onSubmitted: (_) => _submit(),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: const Text('Sign in'),
      ),
    ],
  );
}

class _EmailDialog extends StatefulWidget {
  const _EmailDialog();
  @override
  State<_EmailDialog> createState() => _EmailDialogState();
}

class _EmailDialogState extends State<_EmailDialog> {
  final _ctl = TextEditingController();
  String? _error;
  bool _sent = false;

  Future<void> _submit() async {
    try {
      await AccountApi.emailSignInLink(_ctl.text);
      if (mounted) setState(() => _sent = true);
    } on AccountError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: const Text('Email a sign-in link'),
    content: _sent
        ? const Text(
            'If that address belongs to an account, a link is on its way. It '
            'works once, for 15 minutes. Open it on this device.',
          )
        : TextField(
            controller: _ctl,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'Recovery email',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
    actions: [
      if (!_sent)
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      FilledButton(
        onPressed: _sent ? () => Navigator.pop(context) : _submit,
        child: Text(_sent ? 'Done' : 'Send link'),
      ),
    ],
  );
}

/// Shows a new recovery code once, with copy and a nudge to keep it safe.
Future<void> showRecoveryCode(
  BuildContext context,
  String code, {
  bool replaced = false,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (context) => AlertDialog(
    title: Text(
      replaced ? 'Your new recovery code' : 'Save your recovery code',
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          replaced
              ? 'Recovery codes work once, so your old one has stopped '
                    'working. Keep this one somewhere safe:'
              : 'If you ever lose your passkey and every signed-in device, '
                    'this code gets your name back. Write it down or keep it '
                    'in a password manager. It is shown only now.',
        ),
        const SizedBox(height: 12),
        SelectableText(
          code,
          key: const ValueKey('recovery-code'),
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Clipboard.setData(ClipboardData(text: code)),
        child: const Text('Copy'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('I saved it'),
      ),
    ],
  ),
);
