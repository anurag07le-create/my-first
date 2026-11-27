import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP2. List of lots with search + New lot button;
// each lot opens LotDetailScreen(lotId).
class LotsListScreen extends ConsumerWidget {
  const LotsListScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Lots')),
        body: const Center(child: Text('Building…')),
      );
}
