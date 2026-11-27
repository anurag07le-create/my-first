import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP10. Worker profile: name, section, language switch,
// change PIN, sign out.
class WorkerProfileScreen extends ConsumerWidget {
  const WorkerProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: const Center(child: Text('Building…')),
      );
}
