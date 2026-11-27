import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP6. Create/edit a rate pattern (cut/stitch/trim/iron
// rates for tops and pants).
class PatternFormScreen extends ConsumerWidget {
  final String? patternId;
  const PatternFormScreen({super.key, this.patternId});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: Text(patternId == null ? 'New pattern' : 'Edit pattern')),
        body: const Center(child: Text('Building…')),
      );
}
