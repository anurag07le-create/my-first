import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import 'package:my_first/providers/providers.dart';
import 'dashboard_screen.dart';
import 'lots_list_screen.dart';
import 'more_screen.dart';
import 'pay_screen.dart';
import 'people_screen.dart';

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});
  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    // A read-only viewer gets a money-free subset: Lots, Team, More (no Home
    // dashboard figures, no Pay).
    final readOnly = ref.watch(profileProvider).valueOrNull?.readOnly ?? false;
    final pages = readOnly
        ? const [LotsListScreen(), PeopleScreen(), MoreScreen()]
        : const [DashboardScreen(), LotsListScreen(), PeopleScreen(), PayScreen(), MoreScreen()];
    final destinations = readOnly
        ? [
            NavigationDestination(icon: const Icon(Icons.inventory_2_outlined), selectedIcon: const Icon(Icons.inventory_2), label: tr(context, 'Lots')),
            NavigationDestination(icon: const Icon(Icons.people_outline), selectedIcon: const Icon(Icons.people), label: tr(context, 'Team')),
            NavigationDestination(icon: const Icon(Icons.more_horiz), label: tr(context, 'More')),
          ]
        : [
            NavigationDestination(icon: const Icon(Icons.dashboard_outlined), selectedIcon: const Icon(Icons.dashboard), label: tr(context, 'Home')),
            NavigationDestination(icon: const Icon(Icons.inventory_2_outlined), selectedIcon: const Icon(Icons.inventory_2), label: tr(context, 'Lots')),
            NavigationDestination(icon: const Icon(Icons.people_outline), selectedIcon: const Icon(Icons.people), label: tr(context, 'Team')),
            NavigationDestination(icon: const Icon(Icons.payments_outlined), selectedIcon: const Icon(Icons.payments), label: tr(context, 'Pay')),
            NavigationDestination(icon: const Icon(Icons.more_horiz), label: tr(context, 'More')),
          ];
    final idx = _i < pages.length ? _i : 0;
    return Scaffold(
      body: IndexedStack(index: idx, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: destinations,
      ),
    );
  }
}
