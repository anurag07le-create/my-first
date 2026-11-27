import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP4. Create a lot: mandatory photo, unique challan &
// design, cutting master, patterns, colours + size quantities.
class NewLotScreen extends ConsumerWidget {
  const NewLotScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('New lot')),
        body: const Center(child: Text('Building…')),
      );
}
