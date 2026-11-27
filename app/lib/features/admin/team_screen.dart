import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:my_first/core/supabase.dart';
import 'package:my_first/core/tokens.dart';
import 'package:my_first/features/common/widgets.dart';
import 'package:my_first/models/enums.dart';
import 'package:my_first/providers/providers.dart';

typedef _TeamData = (List<Map<String, dynamic>>, List<Map<String, dynamic>>);

/// Approve/decline role requests, remove logins, reset a worker's PIN.
class TeamScreen extends ConsumerStatefulWidget {
  const TeamScreen({super.key});

  @override
  ConsumerState<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends ConsumerState<TeamScreen> {
  late Future<_TeamData> _future;
  final _pinUser = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _pinUser.dispose();
    super.dispose();
  }

  Future<_TeamData> _load() async {
    final pending = await sb
        .from('profiles')
        .select()
        .not('role_requested', 'is', null)
        .filter('role', 'is', null);
    final approved = await sb.from('profiles').select().not('role', 'is', null);
    return (
      List<Map<String, dynamic>>.from(pending),
      List<Map<String, dynamic>>.from(approved).where((p) => p['status'] != 'removed').toList(),
    );
  }

  void _refresh() => setState(() => _future = _load());

  Future<void> _run(Future<void> Function() action, String okMsg) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showSnack(context, okMsg);
      if (!mounted) return;
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _name(Map<String, dynamic> p) {
    final n = (p['full_name'] as String?)?.trim() ?? '';
    if (n.isNotEmpty) return n;
    final id = '${p['id']}';
    return 'Unnamed (${id.length > 6 ? id.substring(0, 6) : id})';
  }

  Future<void> _resetPin() async {
    final id = _pinUser.text.trim();
    if (id.isEmpty) {
      showSnack(context, tr(context, "Enter the worker's user id"), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final temp = await ref.read(authRepo).adminResetPin(id);
      if (!mounted) return;
      showSnack(context, temp.isEmpty ? tr(context, 'PIN reset') : '${tr(context, 'Temporary PIN')}: $temp');
      _pinUser.clear();
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addLogin() async {
    final res = await showDialog<(String, String)>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _AddLoginDialog(),
    );
    if (res == null || !mounted) return;
    _refresh();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(context, 'Account created')),
        content: SelectableText(
          'Account created for ${res.$1}.\n\nTemporary PIN: ${res.$2}\n\n'
          "Share it — they'll set their own PIN on first login.",
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(tr(context, 'Close'))),
        ],
      ),
    );
  }

  Future<void> _resetFor(Map<String, dynamic> p) async {
    setState(() => _busy = true);
    try {
      final temp = await ref.read(authRepo).adminResetPin('${p['id']}');
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr(context, 'PIN reset')),
          content: SelectableText(
            temp.isEmpty
                ? 'PIN reset for ${_name(p)}.'
                : "Temporary PIN for ${_name(p)}: $temp\n\nShare it — they'll set their own PIN on next login.",
          ),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(tr(context, 'Close'))),
          ],
        ),
      );
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmRemove(Map<String, dynamic> p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(context, 'Remove login?')),
        content: Text('${_name(p)} will no longer be able to use the app.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(context, 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(context, 'Remove'))),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      () async => await sb.from('profiles').update({'role': null, 'status': 'removed'}).eq('id', p['id']),
      tr(context, 'Removed'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Logins & access')),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh), tooltip: tr(context, 'Refresh')),
        ],
      ),
      body: FutureBuilder<_TeamData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const LoadingView();
          if (snap.hasError) {
            return ErrorView(message: '${snap.error}', onRetry: _refresh);
          }
          final (pending, approved) = snap.data!;
          return ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              GradientButton(
                label: tr(context, 'Add a login'),
                icon: Icons.person_add_alt_1,
                onPressed: _busy ? null : _addLogin,
              ),
              SectionTitle(tr(context, 'Waiting for approval')),
              if (pending.isEmpty)
                Text(tr(context, 'No requests right now.'), style: TextStyle(color: scheme.onSurfaceVariant)),
              for (final p in pending)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.sm),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_name(p), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                          'Wants: ${AppRole.fromDb(p['role_requested'] as String?)?.label ?? p['role_requested']}',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        const VGap(Gap.sm),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                                onPressed: _busy
                                    ? null
                                    : () => _run(
                                          () async => await sb.from('profiles').update({
                                            'role': p['role_requested'],
                                            'status': 'active',
                                          }).eq('id', p['id']),
                                          tr(context, 'Approved'),
                                        ),
                                child: Text(tr(context, 'Approve')),
                              ),
                            ),
                            const HGap(Gap.sm),
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                                onPressed: _busy
                                    ? null
                                    : () => _run(
                                          () async => await sb
                                              .from('profiles')
                                              .update({'role_requested': null}).eq('id', p['id']),
                                          tr(context, 'Declined'),
                                        ),
                                child: Text(tr(context, 'Decline')),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              SectionTitle(tr(context, 'Approved logins')),
              if (approved.isEmpty)
                Text(tr(context, 'No approved logins.'), style: TextStyle(color: scheme.onSurfaceVariant)),
              for (final p in approved)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.sm),
                  child: AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_name(p), style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(AppRole.fromDb(p['role'] as String?)?.label ?? '${p['role']}',
                                  style: TextStyle(color: scheme.onSurfaceVariant)),
                              SelectableText(
                                'ID: ${p['id']}',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: scheme.outline),
                              ),
                            ],
                          ),
                        ),
                        if (p['id'] != uid)
                          TextButton(
                            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                            onPressed: _busy ? null : () => _resetFor(p),
                            child: Text(tr(context, 'Reset PIN')),
                          ),
                        if (p['id'] != uid)
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              foregroundColor: AppColors.danger,
                            ),
                            onPressed: _busy ? null : () => _confirmRemove(p),
                            child: Text(tr(context, 'Remove')),
                          ),
                      ],
                    ),
                  ),
                ),
              SectionTitle(tr(context, "Reset a worker's PIN")),
              Text(
                tr(context, "Paste the worker's user id (shown above). A temporary PIN is created for them."),
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const VGap(Gap.sm),
              TextField(
                controller: _pinUser,
                decoration: InputDecoration(
                  labelText: tr(context, 'Worker user id'),
                  border: OutlineInputBorder(),
                ),
              ),
              const VGap(Gap.sm),
              FilledButton.tonal(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: _busy ? null : _resetPin,
                child: Text(tr(context, 'Reset PIN')),
              ),
              const VGap(Gap.xl),
            ],
          );
        },
      ),
    );
  }
}

/// Form dialog to create a login. Pops `(name, tempPin)` on success.
class _AddLoginDialog extends ConsumerStatefulWidget {
  const _AddLoginDialog();

  @override
  ConsumerState<_AddLoginDialog> createState() => _AddLoginDialogState();
}

class _AddLoginDialogState extends ConsumerState<_AddLoginDialog> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _mobile = TextEditingController();
  AppRole? _role;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _mobile.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final mobile = _mobile.text.trim();
    if (name.isEmpty) {
      showSnack(context, tr(context, 'Enter a name'), error: true);
      return;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      showSnack(context, tr(context, 'Enter a valid email'), error: true);
      return;
    }
    if (_role == null) {
      showSnack(context, tr(context, 'Choose a role'), error: true);
      return;
    }
    final tempPin = (100000 + Random().nextInt(900000)).toString();
    setState(() => _busy = true);
    try {
      await ref.read(authRepo).adminCreateUser(
            email: email,
            pin: tempPin,
            role: _role!,
            name: name,
            mobile: mobile.isEmpty ? null : mobile,
          );
      if (mounted) Navigator.pop(context, (name, tempPin));
    } catch (e) {
      if (!mounted) return;
      final msg = e is PostgrestException ? e.message : '$e';
      showSnack(context, msg, error: true);
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr(context, 'Add a login')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: tr(context, 'Name'), border: OutlineInputBorder()),
            ),
            const VGap(Gap.sm),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: InputDecoration(labelText: tr(context, 'Email'), border: OutlineInputBorder()),
            ),
            const VGap(Gap.sm),
            TextField(
              controller: _mobile,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: tr(context, 'Mobile (optional)'), border: OutlineInputBorder()),
            ),
            const VGap(Gap.sm),
            DropdownButtonFormField<AppRole>(
              initialValue: _role,
              isExpanded: true,
              decoration: InputDecoration(labelText: tr(context, 'Role'), border: OutlineInputBorder()),
              items: [
                for (final r in AppRole.values) DropdownMenuItem(value: r, child: Text(r.label)),
              ],
              onChanged: _busy ? null : (r) => setState(() => _role = r),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(tr(context, 'Cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(tr(context, 'Create')),
        ),
      ],
    );
  }
}
