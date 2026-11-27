import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/tokens.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

/// Shown when a user is signed in but has no approved role yet.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _name = TextEditingController();
  AppRole _role = AppRole.stitching;
  bool _busy = false;
  bool _sent = false;

  static const _sections = [
    AppRole.cutting,
    AppRole.stitching,
    AppRole.qc,
    AppRole.trimming,
    AppRole.packing,
  ];

  Future<void> _request() async {
    setState(() => _busy = true);
    try {
      final name = _name.text.trim();
      await ref.read(authRepo).requestRole(_role, fullName: name.isEmpty ? null : name);
      if (mounted) setState(() => _sent = true);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not send the request.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Set up access'),
        actions: [
          TextButton(onPressed: () => ref.read(authRepo).signOut(), child: const Text('Sign out')),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Gap.lg),
          child: _sent
              ? Column(
                  children: [
                    const VGap(40),
                    const EmptyState(
                      icon: Icons.hourglass_top,
                      title: 'Request sent',
                      subtitle: 'The admin will approve your access.',
                    ),
                    const VGap(Gap.lg),
                    FilledButton(
                      onPressed: () => ref.invalidate(profileProvider),
                      child: const Text('Check again'),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Choose your section', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const VGap(Gap.xs),
                    Text('Pick the stage you work at. The admin will approve you.', style: TextStyle(color: scheme.onSurfaceVariant)),
                    const VGap(Gap.lg),
                    TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Your name')),
                    const VGap(Gap.md),
                    DropdownButtonFormField<AppRole>(
                      initialValue: _role,
                      decoration: const InputDecoration(labelText: 'Section'),
                      items: _sections.map((r) => DropdownMenuItem(value: r, child: Text(r.label))).toList(),
                      onChanged: (v) => setState(() => _role = v ?? _role),
                    ),
                    const VGap(Gap.xl),
                    FilledButton(
                      onPressed: _busy ? null : _request,
                      child: _busy
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Request access'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
