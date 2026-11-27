import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP5. People directory: worker cards with photo, phone,
// work types; add/edit opens WorkerFormScreen.
class PeopleScreen extends ConsumerWidget {
  const PeopleScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('People')),
        body: const Center(child: Text('Building…')),
      );
}
