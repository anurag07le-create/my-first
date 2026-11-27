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
  final _pin2 = TextEditingController();
  final _name = TextEditingController();
  bool _signup = false;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _pin.dispose();
    _pin2.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final pin = _pin.text.trim();
    setState(() {
      _error = null;
      _info = null;
    });
    if (!email.contains('@')) return setState(() => _error = 'Enter a valid email.');
    if (pin.length < 6) return setState(() => _error = 'The PIN must be 6 digits.');
    if (_signup && pin != _pin2.text.trim()) return setState(() => _error = 'The two PINs do not match.');

    setState(() => _busy = true);
    try {
      final auth = ref.read(authRepo);
      if (_signup) {
        final active = await auth.signUp(email, pin, fullName: _name.text.trim());
        if (!active) {
          setState(() => _info = 'Account created. Please confirm via the email we sent, then sign in.');
          setState(() => _signup = false);
        }
      } else {
        await auth.signIn(email, pin);
      }
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Gap.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.checkroom, size: 48, color: scheme.primary),
                  const VGap(Gap.md),
                  Text('My First', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const VGap(Gap.xs),
                  Text(_signup ? 'Create your login' : 'Sign in to continue',
                      textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
                  const VGap(Gap.xl),
                  if (_signup) ...[
                    TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Your name')),
                    const VGap(Gap.md),
                  ],
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const VGap(Gap.md),
                  TextField(
                    controller: _pin,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: '6-digit PIN', counterText: ''),
                  ),
                  if (_signup) ...[
                    const VGap(Gap.md),
                    TextField(
                      controller: _pin2,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(labelText: 'Confirm PIN', counterText: ''),
                    ),
                  ],
                  if (_error != null) ...[
                    const VGap(Gap.md),
                    Text(_error!, style: const TextStyle(color: AppColors.danger)),
                  ],
                  if (_info != null) ...[
                    const VGap(Gap.md),
                    Text(_info!, style: const TextStyle(color: AppColors.success)),
                  ],
                  const VGap(Gap.lg),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_signup ? 'Create login' : 'Sign in'),
                  ),
                  const VGap(Gap.sm),
                  TextButton(
                    onPressed: _busy ? null : () => setState(() { _signup = !_signup; _error = null; _info = null; }),
                    child: Text(_signup ? 'I already have a login' : 'First time here? Set up my login'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
