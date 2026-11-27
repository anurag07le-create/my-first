import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP10. Worker's own earnings summary (read-only).
class WorkerPayScreen extends ConsumerWidget {
  const WorkerPayScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('My pay')),
        body: const Center(child: Text('Building…')),
      );
}
