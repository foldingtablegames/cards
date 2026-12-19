import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:qr_flutter/qr_flutter.dart';

import '../services/account_api.dart';
import '../services/profile.dart';
import 'brand.dart';
import 'form_dialog.dart';

/// The link a phone camera opens to start linking on that phone.
Uri linkUrl(String code) =>
    Uri.base.replace(queryParameters: {'link': code}, fragment: '');

/// On a signed-in device: shows a QR code and short code, then asks before
/// adding the new device. Works for plain names and accounts alike.
Future<void> showAddDevice(BuildContext context) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => const _AddDeviceDialog(),
);

class _AddDeviceDialog extends StatefulWidget {
  const _AddDeviceDialog();
  @override
  State<_AddDeviceDialog> createState() => _AddDeviceDialogState();
}

class _AddDeviceDialogState extends State<_AddDeviceDialog> {
  String? _code;
  String _state = 'waiting';
  String? _label;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final code = await AccountApi.linkStart();
      if (!mounted) return;
      setState(() {
        _code = code;
        _state = 'waiting';
        _error = null;
      });
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(seconds: 2), (_) => _check());
    } on AccountError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _check() async {
    final code = _code;
    if (code == null || _state != 'waiting') return;
    try {
      final s = await AccountApi.linkStatus(code);
      if (!mounted) return;
      setState(() {
        _state = s['state'] as String;
        _label = s['label'] as String?;
      });
      if (_state != 'waiting') _poll?.cancel();
    } on AccountError {
      // Try again on the next tick.
    }
  }

  Future<void> _answer(bool approve) async {
    try {
      await AccountApi.linkApprove(_code!, approve);
      if (!mounted) return;
      if (approve) {
        setState(() => _state = 'approved');
      } else {
        Navigator.pop(context);
      }
    } on AccountError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = _code;
    if (_state == 'pending') {
      return AlertDialog(
        title: const Text('Add this device?'),
        content: Text(
          'Add "${_label ?? 'a device'}" to ${profile.name}? It will be able to '
          'play, and change account settings, as you.\n\nOnly say yes if you '
          'are setting it up yourself right now.',
        ),
        actions: [
          TextButton(
            onPressed: () => _answer(false),
            child: const Text('Don\'t allow'),
          ),
          FilledButton(
            onPressed: () => _answer(true),
            child: const Text('Allow'),
          ),
        ],
      );
    }
    if (_state == 'approved') {
      return AlertDialog(
        title: const Text('Device added'),
        content: Text(
          '"${_label ?? 'The device'}" is now signed in as ${profile.name}. You '
          'can sign it out any time under Devices.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      );
    }
    return AlertDialog(
      title: const Text('Add another device'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'On the other device, scan this code with the camera, or open '
              'Folding Table and choose "I already have a name", then '
              '"Code from another device".',
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              )
            else if (_state == 'expired')
              const Text('That code expired.')
            else if (code == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              )
            else ...[
              Container(
                color: BrandColors.chalk,
                padding: const EdgeInsets.all(8),
                child: QrImageView(
                  data: linkUrl(code).toString(),
                  size: 180,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: BrandColors.ink,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: BrandColors.ink,
                  ),
                  semanticsLabel: 'QR code for linking a device',
                ),
              ),
              const SizedBox(height: 12),
              SelectableText(
                code,
                style: display(30),
                key: const ValueKey('link-code'),
              ),
              const SizedBox(height: 4),
              Text(
                'Works once, for 5 minutes.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (_state == 'expired' || _error != null)
          TextButton(onPressed: _start, child: const Text('New code')),
        if (code != null)
          TextButton(
            onPressed: () => Clipboard.setData(
              ClipboardData(text: linkUrl(code).toString()),
            ),
            child: const Text('Copy link'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

/// On the new device: enter (or follow a link with) the code from a device
/// that is already signed in, then wait for it to say yes.
Future<bool?> showLinkThisDevice(BuildContext context, {String? code}) =>
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _LinkThisDeviceDialog(code: code),
    );

class _LinkThisDeviceDialog extends StatefulWidget {
  final String? code;
  const _LinkThisDeviceDialog({this.code});
  @override
  State<_LinkThisDeviceDialog> createState() => _LinkThisDeviceDialogState();
}

class _LinkThisDeviceDialogState extends State<_LinkThisDeviceDialog> {
  late final _ctl = TextEditingController(text: widget.code ?? '');
  String? _error;
  String? _request;
  String _owner = '';
  bool _busy = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    if ((widget.code ?? '').isNotEmpty) _submit();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final (request, owner) = await AccountApi.linkRedeem(_ctl.text);
      if (!mounted) return;
      setState(() {
        _request = request;
        _owner = owner;
      });
      _poll = Timer.periodic(const Duration(seconds: 2), (_) => _check());
    } on AccountError catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  Future<void> _check() async {
    try {
      if (await AccountApi.linkClaim(_request!)) {
        _poll?.cancel();
        if (mounted) Navigator.pop(context, true);
      }
    } on AccountError catch (e) {
      _poll?.cancel();
      if (mounted) {
        setState(() {
          _request = null;
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_request != null) {
      return AlertDialog(
        title: const Text('Check your other device'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Tap Allow on the device that is signed in as '
              '${_owner.isEmpty ? 'your name' : _owner}.',
            ),
            const SizedBox(height: 16),
            const CircularProgressIndicator(),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
        ],
      );
    }
    return FormDialog(
      title: const Text('Code from another device'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'On a device where you are signed in, open your name and choose '
            '"Add another device". Type the code it shows.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctl,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: 'Code',
              hintText: 'K7QM-4XPD',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: const Text('Continue'),
        ),
      ],
    );
  }
}
