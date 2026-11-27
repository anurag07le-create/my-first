import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/supabase.dart';
import '../../providers/providers.dart';
import '../admin/admin_shell.dart';
import '../common/widgets.dart';
import '../worker/worker_shell.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';
import 'set_pin_screen.dart';

/// Decides what to show based on auth + the user's role.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(authStateProvider); // rebuild on sign in/out
    if (sb.auth.currentSession == null) return const LoginScreen();

    final prof = ref.watch(profileProvider);
    return prof.when(
      skipLoadingOnReload: true,
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) => Scaffold(
        body: ErrorView(
          message: 'Could not load your profile.\n$e',
          onRetry: () => ref.invalidate(profileProvider),
        ),
      ),
      data: (p) {
        if (p == null) return const OnboardingScreen();
        if (p.mustResetPin) return const SetPinScreen(); // forced reset of a temp PIN
        if (p.role == null) return const OnboardingScreen();
        if (p.isAdmin) return const AdminShell();
        return const WorkerShell();
      },
    );
  }
}
