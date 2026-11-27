import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/tokens.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final pin = _pin.text.trim();
    setState(() => _error = null);
    if (!email.contains('@')) return setState(() => _error = 'Enter a valid email.');
    if (pin.length < 6) return setState(() => _error = 'The PIN must be 6 digits.');
    setState(() => _busy = true);
    try {
      await ref.read(authRepo).signIn(email, pin);
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase().contains('invalid') ? 'Wrong email or PIN.' : e.message;
      setState(() => _error = msg);
    } catch (_) {
      setState(() => _error = 'Could not sign in. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.hero),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Gap.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: 76,
                      width: 76,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 24, offset: const Offset(0, 10))],
                      ),
                      child: const Icon(Icons.checkroom, size: 40, color: AppColors.primary),
                    ),
                    const VGap(Gap.lg),
                    const Text('My First',
                        style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                    const VGap(4),
                    Text('Workshop production, tracked.',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 15)),
                    const VGap(Gap.xl),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(Radii.xl),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 30, offset: const Offset(0, 14))],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Welcome back', style: Theme.of(context).textTheme.titleLarge),
                          const VGap(2),
                          Text('Sign in to continue', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                          const VGap(Gap.lg),
                          TextField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
                          ),
                          const VGap(Gap.md),
                          TextField(
                            controller: _pin,
                            keyboardType: TextInputType.number,
                            obscureText: true,
                            maxLength: 6,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: const InputDecoration(labelText: '6-digit PIN', counterText: '', prefixIcon: Icon(Icons.lock_outline)),
                          ),
                          if (_error != null) ...[
                            const VGap(Gap.sm),
                            Text(_error!, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600)),
                          ],
                          const VGap(Gap.lg),
                          GradientButton(label: 'Sign in', icon: Icons.arrow_forward, busy: _busy, onPressed: _submit),
                          const VGap(Gap.md),
                          Center(
                            child: Text('Forgot your PIN? Ask your admin to reset it.',
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
