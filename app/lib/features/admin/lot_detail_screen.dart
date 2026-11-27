import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP3. Lot header + stage tabs (Cutting, Stitching, QC,
// Trimming, Packing), assignments, receive/shortage, billing & close, activity.
class LotDetailScreen extends ConsumerWidget {
  final String lotId;
  const LotDetailScreen({super.key, required this.lotId});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Lot')),
        body: const Center(child: Text('Building…')),
      );
}
