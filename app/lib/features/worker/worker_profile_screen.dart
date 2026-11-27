import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/l10n/app_localizations.dart';
import '../../core/tokens.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

class WorkerProfileScreen extends ConsumerWidget {
  const WorkerProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final p = ref.watch(profileProvider).valueOrNull;
    final lang = (p?.language ?? 'en');

    return Scaffold(
      appBar: AppBar(title: Text(l.profile)),
      body: ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          AppCard(
            child: Row(
              children: [
                const CircleAvatar(radius: 28, child: Icon(Icons.person, size: 30)),
                const HGap(Gap.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p?.fullName ?? '',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(p?.role?.label ?? ''),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SectionTitle(l.language),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 52))),
              segments: [
                ButtonSegment(value: 'en', label: Text(l.english)),
                ButtonSegment(value: 'hi', label: Text(l.hindi)),
                ButtonSegment(value: 'gu', label: Text(l.gujarati)),
              ],
              selected: {lang},
              onSelectionChanged: (s) async {
                final repo = ref.read(authRepo);
                try {
                  await repo.setLanguage(s.first);
                  if (!context.mounted) return;
                  ref.invalidate(profileProvider);
                } catch (e) {
                  if (context.mounted) showSnack(context, '$e', error: true);
                }
              },
            ),
          ),
          const VGap(Gap.xl),
          SizedBox(
            height: 52,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.lock_outline),
              label: Text(l.changePin),
              onPressed: () => _changePin(context, ref),
            ),
          ),
          const VGap(Gap.md),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              icon: const Icon(Icons.logout),
              label: Text(l.signOut),
              onPressed: () => ref.read(authRepo).signOut(),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _changePin(BuildContext context, WidgetRef ref) async {
    final l = L.of(context);
    final repo = ref.read(authRepo);
    final ctrl = TextEditingController();
    String? err;
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(l.changePin),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            obscureText: true,
            maxLength: 6,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 24, letterSpacing: 6),
            decoration: InputDecoration(
              labelText: 'New 6-digit PIN',
              errorText: err,
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
            FilledButton(
              onPressed: () {
                if (ctrl.text.length != 6) {
                  setState(() => err = 'PIN must be 6 digits');
                  return;
                }
                Navigator.pop(ctx, ctrl.text);
              },
              child: Text(l.save),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (pin == null || !context.mounted) return;
    try {
      await repo.setPin(pin);
      if (context.mounted) showSnack(context, 'PIN changed');
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }
}
