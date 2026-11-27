import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/providers.dart';
import 'advances_screen.dart';
import 'analytics_screen.dart';
import 'history_screen.dart';
import 'patterns_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';
import 'team_screen.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = <(IconData, String, Widget)>[
      (Icons.grid_view, 'Rate patterns', const PatternsScreen()),
      (Icons.insights_outlined, 'Analytics', const AnalyticsScreen()),
      (Icons.description_outlined, 'Reports', const ReportsScreen()),
      (Icons.account_balance_wallet_outlined, 'Advances', const AdvancesScreen()),
      (Icons.history, 'History', const HistoryScreen()),
      (Icons.badge_outlined, 'Logins & access', const TeamScreen()),
      (Icons.settings_outlined, 'Settings', const SettingsScreen()),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        children: [
          for (final it in items)
            ListTile(
              leading: Icon(it.$1),
              title: Text(it.$2),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => it.$3)),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            onTap: () => ref.read(authRepo).signOut(),
          ),
        ],
      ),
    );
  }
}
