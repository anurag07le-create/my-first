import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/tokens.dart';
import '../../providers/providers.dart';
import 'advances_screen.dart';
import 'analytics_screen.dart';
import 'approvals_screen.dart';
import 'expenses_screen.dart';
import 'history_screen.dart';
import 'patterns_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';
import 'team_screen.dart';
import '../worker/sample_approvals_screen.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prof = ref.watch(profileProvider).valueOrNull;
    final readOnly = prof?.readOnly ?? false;
    // Read-only viewers see only History (money, config & admin actions hidden).
    final items = readOnly
        ? const <(IconData, String, Widget)>[
            (Icons.history, 'History', HistoryScreen()),
          ]
        : <(IconData, String, Widget)>[
            (Icons.fact_check_outlined, 'Sample approvals', const SampleApprovalsScreen()),
            (Icons.grid_view, 'Rate patterns', const PatternsScreen()),
            (Icons.insights_outlined, 'Analytics', const AnalyticsScreen()),
            (Icons.description_outlined, 'Reports', const ReportsScreen()),
            (Icons.receipt_long_outlined, 'Expenses & salaries', const ExpensesScreen()),
            (Icons.account_balance_wallet_outlined, 'Advances', const AdvancesScreen()),
            (Icons.history, 'History', const HistoryScreen()),
            (Icons.badge_outlined, 'Logins & access', const TeamScreen()),
            (Icons.settings_outlined, 'Settings', const SettingsScreen()),
          ];
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'More'))),
      body: ListView(
        children: [
          if (!readOnly) _approvalsTile(context, ref),
          for (final it in items)
            ListTile(
              leading: Icon(it.$1),
              title: Text(tr(context, it.$2)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => it.$3)),
            ),
          const Divider(),
          if (prof?.canShop ?? false)
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: Text(tr(context, 'Switch section')),
              subtitle: Text(tr(context, 'Go to Shop')),
              onTap: () => ref.read(sideProvider.notifier).state = null,
            ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(tr(context, 'Sign out')),
            onTap: () => ref.read(authRepo).signOut(),
          ),
        ],
      ),
    );
  }

  Widget _approvalsTile(BuildContext context, WidgetRef ref) {
    final count = ref.watch(pendingLinesProvider).valueOrNull?.length ?? 0;
    return ListTile(
      leading: const Icon(Icons.fact_check_outlined),
      title: Text(tr(context, 'Approvals')),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (count > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(color: AppColors.warning, borderRadius: BorderRadius.circular(999)),
            child: Text('$count',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        const Icon(Icons.chevron_right),
      ]),
      onTap: () =>
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ApprovalsScreen())),
    );
  }
}
