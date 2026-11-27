import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP9. Worker's jobs waiting at their stage; mark done /
// enter pieces received (+ shortage reason).
class WorkerHomeScreen extends ConsumerWidget {
  const WorkerHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('My work')),
        body: const Center(child: Text('Building…')),
      );
}
