import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
      showSnack(context, "Enter the worker's user id", error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final temp = await ref.read(authRepo).adminResetPin(id);
      if (!mounted) return;
      showSnack(context, temp.isEmpty ? 'PIN reset' : 'Temporary PIN: $temp');
      _pinUser.clear();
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
        title: const Text('Remove login?'),
        content: Text('${_name(p)} will no longer be able to use the app.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      () async => await sb.from('profiles').update({'role': null, 'status': 'removed'}).eq('id', p['id']),
      'Removed',
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Logins & access'),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh), tooltip: 'Refresh'),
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
              const SectionTitle('Waiting for approval'),
              if (pending.isEmpty)
                Text('No requests right now.', style: TextStyle(color: scheme.onSurfaceVariant)),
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
                                          'Approved',
                                        ),
                                child: const Text('Approve'),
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
                                          'Declined',
                                        ),
                                child: const Text('Decline'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              const SectionTitle('Approved logins'),
              if (approved.isEmpty)
                Text('No approved logins.', style: TextStyle(color: scheme.onSurfaceVariant)),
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
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              foregroundColor: AppColors.danger,
                            ),
                            onPressed: _busy ? null : () => _confirmRemove(p),
                            child: const Text('Remove'),
                          ),
                      ],
                    ),
                  ),
                ),
              const SectionTitle("Reset a worker's PIN"),
              Text(
                "Paste the worker's user id (shown above). A temporary PIN is created for them.",
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const VGap(Gap.sm),
              TextField(
                controller: _pinUser,
                decoration: const InputDecoration(
                  labelText: 'Worker user id',
                  border: OutlineInputBorder(),
                ),
              ),
              const VGap(Gap.sm),
              FilledButton.tonal(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: _busy ? null : _resetPin,
                child: const Text('Reset PIN'),
              ),
              const VGap(Gap.xl),
            ],
          );
        },
      ),
    );
  }
}
