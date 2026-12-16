import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';
import 'sample_approvals_screen.dart';
import 'worker_home_screen.dart';
import 'worker_pay_screen.dart';
import 'worker_profile_screen.dart';

class WorkerShell extends ConsumerStatefulWidget {
  const WorkerShell({super.key});
  @override
  ConsumerState<WorkerShell> createState() => _WorkerShellState();
}

class _WorkerShellState extends ConsumerState<WorkerShell> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final roles = ref.watch(profileProvider).valueOrNull?.roles ?? const <AppRole>[];
    // Only a worker (jobber) earns piece pay; pure managers never see money.
    final showPay = roles.any((r) => r.isJobber);
    final showSamples = roles.any((r) => r.isSampleApprover);

    final pages = <Widget>[
      if (showSamples) const SampleApprovalsScreen(),
      const WorkerHomeScreen(),
      if (showPay) const WorkerPayScreen(),
      const WorkerProfileScreen(),
    ];
    final dests = <NavigationDestination>[
      if (showSamples)
        NavigationDestination(
            icon: const Icon(Icons.fact_check_outlined),
            selectedIcon: const Icon(Icons.fact_check),
            label: tr(context, 'Samples')),
      NavigationDestination(
          icon: const Icon(Icons.checklist_outlined),
          selectedIcon: const Icon(Icons.checklist),
          label: tr(context, 'My work')),
      if (showPay)
        NavigationDestination(
            icon: const Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: const Icon(Icons.account_balance_wallet),
            label: tr(context, 'My pay')),
      NavigationDestination(
          icon: const Icon(Icons.person_outline),
          selectedIcon: const Icon(Icons.person),
          label: tr(context, 'Profile')),
    ];
    final idx = _i >= pages.length ? 0 : _i;

    return Scaffold(
      body: IndexedStack(index: idx, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: dests,
      ),
    );
  }
}
