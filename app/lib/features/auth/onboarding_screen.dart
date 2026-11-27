import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/supabase.dart';
import '../../core/tokens.dart';
import '../../data/storage_repo.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';
import '../common/photo_field.dart';
import '../common/widgets.dart';

/// Shown when a signed-in user has no approved role yet (fallback path).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _alt = TextEditingController();
  AppRole _role = AppRole.stitching;
  Uint8List? _photo;
  bool _hasAlt = false;
  bool _busy = false;
  bool _sent = false;

  static const _sections = [
    AppRole.cutting, AppRole.stitching, AppRole.qc, AppRole.trimming, AppRole.packing,
  ];

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _alt.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    final name = _name.text.trim();
    if (name.isEmpty) return showSnack(context, 'Please enter your name.', error: true);
    if (_mobile.text.replaceAll(RegExp(r'\D'), '').length < 7) {
      return showSnack(context, 'Please enter your mobile number.', error: true);
    }
    if (_photo == null) return showSnack(context, 'Please add your photo.', error: true);
    setState(() => _busy = true);
    try {
      final id = uid;
      String? photoPath;
      if (id != null) {
        photoPath = await ref.read(storageRepo).upload(StorageRepo.workerBucket, _photo!, 'profiles/$id.jpg');
      }
      await ref.read(authRepo).requestRole(_role,
          fullName: name,
          photoPath: photoPath,
          mobile: _mobile.text.trim(),
          altMobile: _hasAlt ? _alt.text.trim() : null);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) showSnack(context, 'Could not send the request: $e', error: true);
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
        actions: [TextButton(onPressed: () => ref.read(authRepo).signOut(), child: const Text('Sign out'))],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Gap.lg),
          child: _sent
              ? Column(
                  children: [
                    const VGap(40),
                    const EmptyState(icon: Icons.hourglass_top, title: 'Request sent', subtitle: 'The admin will approve your access.'),
                    const VGap(Gap.lg),
                    GradientButton(label: 'Check again', onPressed: () => ref.invalidate(profileProvider)),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Set up your access', style: Theme.of(context).textTheme.headlineSmall),
                    const VGap(Gap.xs),
                    Text('Add your details and section. The admin will approve you.',
                        style: TextStyle(color: scheme.onSurfaceVariant)),
                    const VGap(Gap.lg),
                    PhotoField(label: 'Your photo', onChanged: (b) => _photo = b),
                    const VGap(Gap.md),
                    TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Your name')),
                    const VGap(Gap.md),
                    TextField(
                      controller: _mobile,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(labelText: 'Mobile number'),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _hasAlt,
                      onChanged: (v) => setState(() => _hasAlt = v ?? false),
                      title: const Text('I have an alternate number'),
                    ),
                    if (_hasAlt) ...[
                      TextField(
                        controller: _alt,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(labelText: 'Alternate number'),
                      ),
                      const VGap(Gap.md),
                    ],
                    const VGap(Gap.md),
                    DropdownButtonFormField<AppRole>(
                      initialValue: _role,
                      decoration: const InputDecoration(labelText: 'Section'),
                      items: _sections.map((r) => DropdownMenuItem(value: r, child: Text(r.label))).toList(),
                      onChanged: (v) => setState(() => _role = v ?? _role),
                    ),
                    const VGap(Gap.xl),
                    GradientButton(label: 'Request access', busy: _busy, onPressed: _request),
                  ],
                ),
        ),
      ),
    );
  }
}
