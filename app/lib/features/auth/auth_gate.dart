import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/supabase.dart';
import '../../providers/providers.dart';
import '../admin/admin_shell.dart';
import '../common/widgets.dart';
import '../handwork/handwork_screen.dart';
import '../shop/shop_shell.dart';
import '../shop/side_chooser_screen.dart';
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
        if (p.role == null && p.roles.isEmpty) return const OnboardingScreen();

        // Admins and read-only viewers both use the admin shell (the viewer sees
        // a money-free, read-only subset); other roles get the worker shell.
        Widget factoryShell() => (p.isAdmin || p.readOnly) ? const AdminShell() : const WorkerShell();

        // Shop-only user: straight into the shop.
        if (p.canShop && !p.canFactory) return const ShopShell();
        // Both sides: show the chooser until a side is picked.
        if (p.hasBothSides) {
          final side = ref.watch(sideProvider);
          if (side == 'shop') return const ShopShell();
          if (side == 'factory') return factoryShell();
          if (side == 'handwork' && p.canHandwork) return const HandworkScreen();
          return const SideChooserScreen();
        }
        return factoryShell();
      },
    );
  }
}
