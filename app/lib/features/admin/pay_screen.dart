import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP7. Dues by person & section, mark paid (cash/UPI),
// payment slip, history.
class PayScreen extends ConsumerWidget {
  const PayScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Pay')),
        body: const Center(child: Text('Building…')),
      );
}
