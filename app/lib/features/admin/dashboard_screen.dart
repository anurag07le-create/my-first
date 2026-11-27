import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP1. Admin landing: KPIs (pieces per stage, today's
// output, outstanding money, lots overdue) + quick search.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('My First')),
        body: const Center(child: Text('Building…')),
      );
}
