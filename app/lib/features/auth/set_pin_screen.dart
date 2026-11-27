import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/tokens.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

/// Forced screen when a user still has a temporary PIN: they set their own.
class SetPinScreen extends ConsumerStatefulWidget {
  const SetPinScreen({super.key});
  @override
  ConsumerState<SetPinScreen> createState() => _SetPinScreenState();
}

class _SetPinScreenState extends ConsumerState<SetPinScreen> {
  final _pin = TextEditingController();
  final _pin2 = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    _pin2.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final pin = _pin.text.trim();
    setState(() => _error = null);
    if (pin.length < 6) return setState(() => _error = 'The PIN must be 6 digits.');
    if (pin != _pin2.text.trim()) return setState(() => _error = 'The two PINs do not match.');
    setState(() => _busy = true);
    try {
      final auth = ref.read(authRepo);
      await auth.setPin(pin);
      await auth.clearMustReset();
      ref.invalidate(profileProvider);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not set your PIN. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        actions: [TextButton(onPressed: () => ref.read(authRepo).signOut(), child: const Text('Sign out'))],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Gap.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 68,
                    width: 68,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(gradient: AppColors.brand, borderRadius: BorderRadius.circular(20)),
                    child: const Icon(Icons.lock_reset, size: 34, color: Colors.white),
                  ),
                  const VGap(Gap.lg),
                  Text('Set your PIN', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
                  const VGap(Gap.xs),
                  Text('Choose a 6-digit PIN only you know. You will use it to sign in.',
                      textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
                  const VGap(Gap.xl),
                  TextField(
                    controller: _pin,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'New 6-digit PIN', counterText: ''),
                  ),
                  const VGap(Gap.md),
                  TextField(
                    controller: _pin2,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Confirm PIN', counterText: ''),
                  ),
                  if (_error != null) ...[
                    const VGap(Gap.sm),
                    Text(_error!, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
                  ],
                  const VGap(Gap.lg),
                  GradientButton(label: 'Save PIN', busy: _busy, onPressed: _save),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
