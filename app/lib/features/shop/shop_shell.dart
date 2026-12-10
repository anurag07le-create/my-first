import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import 'shop_challan_screen.dart';
import 'shop_history_screen.dart';
import 'shop_inward_screen.dart';
import 'shop_more_screen.dart';
import 'shop_stock_screen.dart';

class ShopShell extends ConsumerStatefulWidget {
  const ShopShell({super.key});
  @override
  ConsumerState<ShopShell> createState() => _ShopShellState();
}

class _ShopShellState extends ConsumerState<ShopShell> {
  int _i = 0;
  static const _pages = [
    ShopStockScreen(),
    ShopInwardScreen(),
    ShopChallanScreen(),
    ShopHistoryScreen(),
    ShopMoreScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _i, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.inventory_outlined), selectedIcon: const Icon(Icons.inventory), label: tr(context, 'Stock')),
          NavigationDestination(icon: const Icon(Icons.call_received), label: tr(context, 'Inward')),
          NavigationDestination(icon: const Icon(Icons.receipt_long_outlined), selectedIcon: const Icon(Icons.receipt_long), label: tr(context, 'Challan')),
          NavigationDestination(icon: const Icon(Icons.history), label: tr(context, 'History')),
          NavigationDestination(icon: const Icon(Icons.more_horiz), label: tr(context, 'More')),
        ],
      ),
    );
  }
}
