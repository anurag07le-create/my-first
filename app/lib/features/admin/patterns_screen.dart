import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP6. List of rate patterns; add/edit opens PatternFormScreen.
class PatternsScreen extends ConsumerWidget {
  const PatternsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Rate patterns')),
        body: const Center(child: Text('Building…')),
      );
}
