import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import '../services/profile.dart';

/// Pick a username to appear on leaderboards. No account or email.
Future<void> showNameDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _NameDialog());

class _NameDialog extends StatefulWidget {
  const _NameDialog();
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _ctl = TextEditingController();
  String? _error;
  bool _busy = false;
  bool _restore = false;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    if (_restore) {
      final ok = await profile.restore(_ctl.text);
      if (!mounted) return;
      if (ok) return Navigator.pop(context);
      setState(() {
        _busy = false;
        _error = 'That recovery code doesn\'t look right.';
      });
      return;
    }
    final err = await profile.claim(_ctl.text);
    if (!mounted) return;
    if (err == null) return Navigator.pop(context);
    setState(() {
      _busy = false;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (profile.named) {
      return AlertDialog(
        title: Text('You are ${profile.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your name is saved in this browser. To use it on another device, copy this recovery code and keep it private:',
            ),
            const SizedBox(height: 8),
            SelectableText(
              profile.recoveryCode!,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Clipboard.setData(ClipboardData(text: profile.recoveryCode!)),
            child: const Text('Copy code'),
          ),
          TextButton(
            onPressed: () async {
              await profile.signOut();
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Forget on this device'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      );
    }
    return AlertDialog(
      title: Text(_restore ? 'Restore your name' : 'Choose a username'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _restore ? 'Paste the recovery code from your other device.' : 'No account needed. Your name tracks your high scores and skill rating. It is saved in this browser.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctl,
            autofocus: true,
            decoration: InputDecoration(
              labelText: _restore ? 'Recovery code' : 'Username',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
          TextButton(
            onPressed: () => setState(() => _restore = !_restore),
            child: Text(
              _restore ? 'Choose a new name instead' : 'I already have a name',
            ),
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
          child: Text(_restore ? 'Restore' : 'Claim name'),
        ),
      ],
    );
  }
}
