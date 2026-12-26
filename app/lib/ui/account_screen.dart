import 'package:flutter/services.dart';
import 'package:ftg_core/ftg_core.dart';
import 'package:material_ui/material_ui.dart' hide Card;

import '../services/account_api.dart';
import '../services/passkeys.dart';
import '../services/profile.dart';
import 'brand.dart';
import 'form_dialog.dart';
import 'link_device.dart';
import 'name_dialog.dart';
import 'privacy.dart';

Future<void> openAccount(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const AccountScreen()));

/// The signed-in player's name, optional account, devices, profile, friends
/// and data. Everything here is optional: games never need any of it.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  Map<String, dynamic>? _s;
  String? _error;
  bool _email = false;
  final _friend = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
    AccountApi.emailEnabled().then((on) {
      if (mounted) setState(() => _email = on);
    });
  }

  Future<void> _load() => _run(AccountApi.summary);

  /// Runs an account call and shows the new state, or the error.
  Future<void> _run(Future<Map<String, dynamic>> Function() call) async {
    try {
      final s = await call();
      if (mounted) {
        setState(() {
          _s = s;
          _error = null;
        });
      }
    } on AccountError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _createAccount() async {
    try {
      final code = await AccountApi.addPasskey();
      if (!mounted) return;
      if (code != null) await showRecoveryCode(context, code);
      await _load();
    } on AccountError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _newRecovery() async {
    final ok = await _confirm(
      'Make a new recovery code?',
      'Your current code will stop working.',
      'Make new code',
    );
    if (!ok) return;
    try {
      final code = await AccountApi.newRecoveryCode();
      if (mounted) await showRecoveryCode(context, code, replaced: true);
      await _load();
    } on AccountError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _editEmail(bool has) async {
    if (has) {
      final ok = await _confirm(
        'Remove your recovery email?',
        'You can still sign in with a passkey, another device or your '
            'recovery code.',
        'Remove',
      );
      if (ok) await _run(() => AccountApi.setEmail(null));
      return;
    }
    final ctl = TextEditingController();
    final email = await showDialog<String>(
      context: context,
      builder: (context) => FormDialog(
        title: const Text('Add a recovery email'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Optional. If you lose every passkey and device, we can email '
              'you a sign-in link. We keep only a scrambled form of the '
              'address (a keyed hash), so we can\'t read it, and we never '
              'send anything else.',
            ),
            TextField(
              controller: ctl,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (email != null && email.trim().isNotEmpty) {
      await _run(() => AccountApi.setEmail(email));
    }
  }

  Future<void> _export() async {
    try {
      final json = await AccountApi.export();
      if (!mounted) return;
      if (Passkeys.download('folding-table-${profile.name}.json', json)) {
        _toast('Saved your data as a file.');
      } else {
        await Clipboard.setData(ClipboardData(text: json));
        _toast('Copied your data to the clipboard.');
      }
    } on AccountError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _delete() async {
    final account = _s?['account'] == true;
    final ok = await _confirm(
      account ? 'Delete your account?' : 'Delete your name?',
      'This removes ${profile.name}${account ? ', its passkeys, devices, '
                    'friends, profile and rating history' : ''}, and every '
          'rating and high score, from the server for good. The name becomes '
          'free for anyone to claim. Passkeys saved in your password manager '
          'stop working; you can delete them there too.',
      'Delete for good',
      danger: true,
    );
    if (!ok) return;
    try {
      await AccountApi.delete();
      if (!mounted) return;
      Navigator.pop(context);
    } on AccountError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _signOut() async {
    final account = _s?['account'] == true;
    final ok = await _confirm(
      'Sign out on this device?',
      account
          ? 'Sign back in any time with a passkey, another device or your '
                'recovery code.'
          : 'Your name has no account, so you need your recovery code or '
                'another signed-in device to get it back here.',
      'Sign out',
    );
    if (!ok) return;
    final me = (_s?['devices'] as List?)?.cast<Map>().where(
      (d) => d['current'] == true,
    );
    if (me != null && me.isNotEmpty) {
      await AccountApi.removeDevice(me.first['id'] as String)
          .catchError((_) => <String, dynamic>{});
    }
    await profile.signOut();
    if (mounted) Navigator.pop(context);
  }

  Future<bool> _confirm(
    String title,
    String body,
    String action, {
    bool danger = false,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: danger
                  ? FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error,
                    )
                  : null,
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return Scaffold(
      appBar: AppBar(title: Text(profile.name ?? 'Your name')),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final pad = box.maxWidth < 600 ? 16.0 : 32.0;
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(pad, pad, pad, pad * 2),
                  children: [
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    if (s == null && _error == null)
                      const Center(child: CircularProgressIndicator())
                    else if (s != null) ...[
                      if (s['account'] == true)
                        ..._accountSections(s)
                      else
                        ..._nameSections(s),
                      ..._shared(s),
                    ],
                    const SizedBox(height: 24),
                    const PrivacyNote(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ---- A plain name (no account) ----

  List<Widget> _nameSections(Map<String, dynamic> s) => [
    _heading(
      'Keep your name on every device',
      'Your name is saved in this browser only. Clearing browser data '
          'loses it. A free account fixes that, and stays optional: you can '
          'keep playing exactly as you are.',
    ),
    const _Perks(),
    const SizedBox(height: 12),
    if (Passkeys.supported)
      FilledButton.icon(
        key: const ValueKey('create-account'),
        icon: const Icon(Icons.key_outlined),
        label: const Text('Create an account with a passkey'),
        onPressed: _createAccount,
      )
    else
      const Text(
        'Passkeys need a browser that supports them, on the official site. '
        'You can still add another device below.',
      ),
    const SizedBox(height: 8),
    Text(
      'A passkey is stored by your phone, computer or password manager and '
      'unlocked with your fingerprint, face or PIN. No email, no password. '
      'We keep only its public key.',
      style: Theme.of(context).textTheme.bodySmall,
    ),
    _heading('Older recovery code', 'Moves this name to another device.'),
    SelectableText(
      profile.recoveryCode ?? '',
      style: const TextStyle(fontFamily: 'monospace'),
    ),
    Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: () =>
            Clipboard.setData(ClipboardData(text: profile.recoveryCode ?? '')),
        child: const Text('Copy code'),
      ),
    ),
  ];

  // ---- An account ----

  List<Widget> _accountSections(Map<String, dynamic> s) {
    final passkeys = (s['passkeys'] as List).cast<Map>();
    final friends = (s['friends'] as List).cast<Map>();
    final requests = (s['requests'] as List).cast<String>();
    final history = (s['history'] as Map).cast<String, dynamic>();
    return [
      Text(
        'Account since ${_date(s['since'])}',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      _heading('Passkeys', 'Sign in on any device with one of these.'),
      for (final p in passkeys)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.key_outlined),
          title: Text(p['label'] as String),
          subtitle: Text(
            'Added ${_date(p['added'])}'
            '${p['lastUsed'] != null ? ' · last used ${_date(p['lastUsed'])}' : ''}',
          ),
          trailing: IconButton(
            tooltip: 'Remove passkey',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (await _confirm(
                'Remove this passkey?',
                passkeys.length == 1
                    ? 'It is your only passkey. You can still sign in with '
                          'another device or your recovery code.'
                    : 'Devices already signed in stay signed in.',
                'Remove',
              )) {
                await _run(() => AccountApi.removePasskey(p['id'] as String));
              }
            },
          ),
        ),
      if (Passkeys.supported)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Add a passkey'),
            onPressed: _createAccount,
          ),
        ),
      _heading('Recovery', 'For when every passkey and device is gone.'),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.password),
        title: const Text('Recovery code'),
        subtitle: Text(
          s['hasRecoveryCode'] == true
              ? 'Saved when you made it. Lost it? Make a new one.'
              : 'None yet.',
        ),
        trailing: TextButton(
          onPressed: _newRecovery,
          child: const Text('New code'),
        ),
      ),
      if (_email || s['hasEmail'] == true)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.mail_outline),
          title: const Text('Recovery email (optional)'),
          subtitle: Text(
            s['hasEmail'] == true
                ? 'Added. Stored only as a scrambled form, used only for '
                      'sign-in links.'
                : 'Not added. Never needed.',
          ),
          trailing: TextButton(
            onPressed: () => _editEmail(s['hasEmail'] == true),
            child: Text(s['hasEmail'] == true ? 'Remove' : 'Add'),
          ),
        ),
      _heading(
        'Profile',
        'Your ratings and rating history. Private unless you share it.',
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Public profile'),
        subtitle: const Text(
          'Lets anyone see your ratings and history by your name. Off: only '
          'you see them (leaderboards still list your name and rating).',
        ),
        value: s['publicProfile'] == true,
        onChanged: (v) => _run(() => AccountApi.setPublicProfile(v)),
      ),
      _Ratings(
        ratings: (s['ratings'] as Map).cast<String, dynamic>(),
        history: history,
      ),
      _heading(
        'Friends',
        'Add each other by name to see who is online and invite them to '
            'your table.',
      ),
      for (final r in requests)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.person_add_alt),
          title: Text(r),
          subtitle: const Text('Added you as a friend'),
          trailing: Wrap(
            children: [
              TextButton(
                onPressed: () => _run(() => AccountApi.removeFriend(r)),
                child: const Text('Ignore'),
              ),
              TextButton(
                onPressed: () => _run(() => AccountApi.addFriend(r)),
                child: const Text('Add back'),
              ),
            ],
          ),
        ),
      for (final f in friends)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            Icons.circle,
            size: 12,
            color: f['online'] == true
                ? BrandColors.felt
                : BrandScheme.of(context).stone,
          ),
          title: Text(f['name'] as String),
          subtitle: Text(
            f['mutual'] != true
                ? 'Waiting for them to add you back'
                : f['online'] == true
                ? 'Online'
                : 'Offline',
          ),
          trailing: IconButton(
            tooltip: 'Remove friend',
            icon: const Icon(Icons.close),
            onPressed: () =>
                _run(() => AccountApi.removeFriend(f['name'] as String)),
          ),
        ),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _friend,
              decoration: const InputDecoration(labelText: 'Friend\'s name'),
              onSubmitted: (_) => _addFriend(),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: _addFriend, child: const Text('Add')),
        ],
      ),
    ];
  }

  Future<void> _addFriend() async {
    final name = _friend.text.trim();
    if (name.isEmpty) return;
    await _run(() => AccountApi.addFriend(name));
    if (_error == null) _friend.clear();
  }

  // ---- Both ----

  List<Widget> _shared(Map<String, dynamic> s) {
    final devices = (s['devices'] as List).cast<Map>();
    return [
      _heading('Devices', 'Signed in as ${profile.name}.'),
      for (final d in devices)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.devices_outlined),
          title: Text(
            '${d['label']}${d['current'] == true ? ' (this device)' : ''}',
          ),
          subtitle: Text('Last used ${_date(d['lastSeen'])}'),
          trailing: d['current'] == true
              ? null
              : IconButton(
                  tooltip: 'Sign out that device',
                  icon: const Icon(Icons.logout),
                  onPressed: () =>
                      _run(() => AccountApi.removeDevice(d['id'] as String)),
                ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: const Icon(Icons.qr_code_2),
          label: const Text('Add another device'),
          onPressed: () async {
            await showAddDevice(context);
            await _load();
          },
        ),
      ),
      _heading(
        'Your data',
        'Everything the server keeps about you, yours to take or delete.',
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.download_outlined),
            label: const Text('Download my data'),
            onPressed: _export,
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('Sign out here'),
            onPressed: _signOut,
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.delete_forever_outlined),
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            label: Text(
              s['account'] == true ? 'Delete my account' : 'Delete my name',
            ),
            onPressed: _delete,
          ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextButton(
          onPressed: () => showPrivacySummary(context),
          child: const Text('What we store, in brief'),
        ),
      ),
    ];
  }

  Widget _heading(String title, String subtitle) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: display(20)),
        const SizedBox(height: 4),
        Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
      ],
    ),
  );

  static String _date(Object? iso) {
    final d = DateTime.tryParse(iso as String? ?? '');
    if (d == null) return '';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}

class _Perks extends StatelessWidget {
  const _Perks();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Perk(
        Icons.devices_outlined,
        'Your name, ratings and scores on every device',
      ),
      _Perk(Icons.show_chart, 'Full rating history and an optional profile'),
      _Perk(
        Icons.people_outline,
        'Friends: see who is online, invite them to your table',
      ),
      _Perk(
        Icons.lock_outline,
        'Nothing personal: no email, password or real name',
      ),
    ],
  );
}

class _Perk extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Perk(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: BrandScheme.of(context).graphite),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

/// Current rating per game, with a small line of its history.
class _Ratings extends StatelessWidget {
  final Map<String, dynamic> ratings;
  final Map<String, dynamic> history;
  const _Ratings({required this.ratings, required this.history});

  String _name(String id) =>
      gameCatalog.where((g) => g.id == id).firstOrNull?.name ?? id;

  @override
  Widget build(BuildContext context) {
    if (ratings.isEmpty) {
      return const Text('Play a rated game online to get a rating.');
    }
    return Column(
      children: [
        for (final e in ratings.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_name(e.key)),
            subtitle: Text(
              '${e.value['games']} games · ${e.value['wins']} wins',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (history[e.key] case final List h when h.length > 1)
                  Semantics(
                    label: 'Rating history, ${h.length} games',
                    child: SizedBox(
                      width: 96,
                      height: 28,
                      child: CustomPaint(
                        painter: _Sparkline([
                          for (final p in h) ((p as List)[1] as num).toDouble(),
                        ]),
                      ),
                    ),
                  ),
                const SizedBox(width: 12),
                Text('${e.value['rating']}', style: display(20)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Sparkline extends CustomPainter {
  final List<double> values;
  _Sparkline(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    final lo = values.reduce((a, b) => a < b ? a : b);
    final hi = values.reduce((a, b) => a > b ? a : b);
    final span = (hi - lo).abs() < 1 ? 1.0 : hi - lo;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height * (1 - (values[i] - lo) / span);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = BrandColors.felt
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Sparkline old) => old.values != values;
}
