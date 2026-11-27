import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP5. Add/edit a worker: name, mobile, alt mobile,
// mandatory photo, Aadhaar (masked), work types.
class WorkerFormScreen extends ConsumerWidget {
  final String? workerId;
  const WorkerFormScreen({super.key, this.workerId});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: Text(workerId == null ? 'Add person' : 'Edit person')),
        body: const Center(child: Text('Building…')),
      );
}
