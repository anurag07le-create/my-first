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

  List<AppRole> _rolesOf(Map<String, dynamic> p) {
    final list = (p['roles'] as List?)?.map((e) => AppRole.fromDb('$e')).whereType<AppRole>().toList() ??
        const <AppRole>[];
    if (list.isNotEmpty) return list;
    final r = AppRole.fromDb(p['role'] as String?);
    return r == null ? const [] : [r];
  }

  String _rolesLabel(Map<String, dynamic> p) {
    final roles = _rolesOf(p);
    return roles.isEmpty ? '${p['role'] ?? ''}' : roles.map((r) => r.label).join(' · ');
  }

  Future<void> _editRoles(Map<String, dynamic> p) async {
    final sel = _rolesOf(p).toSet();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(tr(context, 'Access')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_name(p), style: const TextStyle(fontWeight: FontWeight.w700)),
              const VGap(Gap.sm),
              Text(tr(context, 'Give this person one or more accesses.'),
                  style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant, fontSize: 13)),
              const VGap(Gap.sm),
              _RolePicker(
                selected: sel,
                onToggle: (r, s) => setS(() => s ? sel.add(r) : sel.remove(r)),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(context, 'Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(context, 'Save'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await _run(() => ref.read(authRepo).adminSetRoles('${p['id']}', sel.toList()), tr(context, 'Saved'));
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
                        if ((p['alter_no'] as String?)?.isNotEmpty ?? false)
                          Text('${tr(context, 'Alter number')}: ${p['alter_no']}',
                              style: const TextStyle(
                                  color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w700)),
                        const VGap(Gap.sm),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                                onPressed: _busy
                                    ? null
                                    : () => _run(
                                          () async {
                                            final r = AppRole.fromDb(p['role_requested'] as String?);
                                            await ref.read(authRepo).adminSetRoles(
                                                '${p['id']}', r == null ? const [] : [r]);
                                          },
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
                              Text(_rolesLabel(p),
                                  style: TextStyle(color: scheme.onSurfaceVariant)),
                              if ((p['alter_no'] as String?)?.isNotEmpty ?? false)
                                Text('${tr(context, 'Alter number')}: ${p['alter_no']}',
                                    style: const TextStyle(
                                        color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w700)),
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
                          PopupMenuButton<String>(
                            onSelected: _busy
                                ? null
                                : (v) {
                                    if (v == 'roles') _editRoles(p);
                                    if (v == 'pin') _resetFor(p);
                                    if (v == 'remove') _confirmRemove(p);
                                  },
                            itemBuilder: (_) => [
                              PopupMenuItem(value: 'roles', child: Text(tr(context, 'Access'))),
                              PopupMenuItem(value: 'pin', child: Text(tr(context, 'Reset PIN'))),
                              PopupMenuItem(
                                value: 'remove',
                                child: Text(tr(context, 'Remove'),
                                    style: const TextStyle(color: AppColors.danger)),
                              ),
                            ],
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
  final Set<AppRole> _roles = {};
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
    if (_roles.isEmpty) {
      showSnack(context, tr(context, 'Choose a role'), error: true);
      return;
    }
    final tempPin = (100000 + Random().nextInt(900000)).toString();
    setState(() => _busy = true);
    try {
      final primary = _roles.contains(AppRole.admin) ? AppRole.admin : _roles.first;
      final id = await ref.read(authRepo).adminCreateUser(
            email: email,
            pin: tempPin,
            role: primary,
            name: name,
            mobile: mobile.isEmpty ? null : mobile,
          );
      if (_roles.length > 1 && id.isNotEmpty) {
        await ref.read(authRepo).adminSetRoles(id, _roles.toList());
      }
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
            Align(
              alignment: Alignment.centerLeft,
              child: Text(tr(context, 'Access (pick one or more)'),
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
            ),
            const VGap(Gap.xs),
            _RolePicker(
              selected: _roles,
              enabled: !_busy,
              onToggle: (r, s) => setState(() => s ? _roles.add(r) : _roles.remove(r)),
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

/// Role chips grouped as Managers (assign, no money) / Workers (do work, paid) / Admin.
class _RolePicker extends StatelessWidget {
  final Set<AppRole> selected;
  final void Function(AppRole role, bool on) onToggle;
  final bool enabled;
  const _RolePicker({required this.selected, required this.onToggle, this.enabled = true});

  static const _groups = <(String, List<AppRole>)>[
    ('Managers — assign work, no money', [
      AppRole.cutting,
      AppRole.stitch_incharge,
      AppRole.qc,
      AppRole.trim_incharge,
      AppRole.pack_incharge,
    ]),
    ('Workers — do the work, get paid', [AppRole.stitching, AppRole.trimming, AppRole.packing]),
    ('Shop — raw material / cloth', [AppRole.shop, AppRole.shop_manager]),
    ('Sample & view-only', [AppRole.sample_approver, AppRole.viewer]),
    ('Admin — everything', [AppRole.admin]),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final g in _groups) ...[
          Text(tr(context, g.$1),
              style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700, fontSize: 12)),
          const VGap(Gap.xs),
          Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: [
            for (final r in g.$2)
              FilterChip(
                label: Text(r.label),
                selected: selected.contains(r),
                onSelected: enabled ? (s) => onToggle(r, s) : null,
              ),
          ]),
          const VGap(Gap.md),
        ],
      ],
    );
  }
}
