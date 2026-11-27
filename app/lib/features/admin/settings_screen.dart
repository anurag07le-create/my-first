import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import 'package:my_first/core/supabase.dart';
import 'package:my_first/core/tokens.dart';
import 'package:my_first/features/common/widgets.dart';
import 'package:my_first/providers/providers.dart';

/// Workshop name, language, PIN, sign out.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late Future<Map<String, dynamic>?> _workshop;
  final _name = TextEditingController();
  String? _loadedId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _workshop = _loadWorkshop();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>?> _loadWorkshop() async {
    final row = await sb.from('workshops').select('id, name').limit(1).maybeSingle();
    if (!mounted) return row;
    if (row != null) {
      _loadedId = row['id'] as String?;
      _name.text = (row['name'] as String?) ?? '';
    }
    return row;
  }

  Future<void> _saveName() async {
    final v = _name.text.trim();
    if (v.isEmpty || _loadedId == null) {
      showSnack(context, tr(context, 'Enter a workshop name'), error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await sb.from('workshops').update({'name': v}).eq('id', _loadedId!);
      if (mounted) showSnack(context, tr(context, 'Saved'));
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setLang(String code) async {
    try {
      await ref.read(authRepo).setLanguage(code);
      ref.invalidate(profileProvider);
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _changePin() async {
    final c = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(context, 'Change PIN')),
        content: TextField(
          controller: c,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: InputDecoration(labelText: tr(context, 'New 6-digit PIN'), counterText: ''),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr(context, 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(tr(context, 'Save'))),
        ],
      ),
    );
    c.dispose();
    if (pin == null) return;
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      if (mounted) showSnack(context, tr(context, 'PIN must be 6 digits'), error: true);
      return;
    }
    try {
      await ref.read(authRepo).setPin(pin);
      if (mounted) showSnack(context, tr(context, 'PIN changed'));
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(profileProvider).valueOrNull?.language ?? 'en';
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Settings'))),
      body: ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          SectionTitle(tr(context, 'Workshop')),
          FutureBuilder<Map<String, dynamic>?>(
            future: _workshop,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const SizedBox(height: 80, child: LoadingView());
              }
              if (snap.hasError || snap.data == null) {
                return Text(snap.hasError ? '${snap.error}' : tr(context, 'No workshop found.'));
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _name,
                      decoration: InputDecoration(
                        labelText: tr(context, 'Workshop name'),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const HGap(Gap.sm),
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                      onPressed: _saving ? null : _saveName,
                      child: Text(tr(context, 'Save')),
                    ),
                  ),
                ],
              );
            },
          ),
          SectionTitle(tr(context, 'App language')),
          SegmentedButton<String>(
            style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48))),
            segments: const [
              ButtonSegment(value: 'en', label: Text('English')),
              ButtonSegment(value: 'hi', label: Text('हिन्दी')),
              ButtonSegment(value: 'gu', label: Text('ગુજરાતી')),
            ],
            selected: {lang},
            onSelectionChanged: (s) => _setLang(s.first),
          ),
          SectionTitle(tr(context, 'Account')),
          ListTile(
            minTileHeight: 56,
            leading: const Icon(Icons.pin_outlined),
            title: Text(tr(context, 'Change PIN')),
            onTap: _changePin,
          ),
          ListTile(
            minTileHeight: 56,
            leading: const Icon(Icons.logout, color: AppColors.danger),
            title: Text(tr(context, 'Sign out')),
            onTap: () async {
              try {
                final auth = ref.read(authRepo);
                Navigator.of(context).popUntil((r) => r.isFirst);
                await auth.signOut();
              } catch (e) {
                if (context.mounted) showSnack(context, '$e', error: true);
              }
            },
          ),
          const VGap(Gap.xl),
          Center(
            child: Text(
              'My First · v1.0.0',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Theme.of(context).colorScheme.outline),
            ),
          ),
        ],
      ),
    );
  }
}
