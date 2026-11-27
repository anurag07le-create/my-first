import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// STUB — implemented by WP11. Approve/decline role requests; list & remove
// approved logins; reset a worker's PIN.
class TeamScreen extends ConsumerWidget {
  const TeamScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Logins & access')),
        body: const Center(child: Text('Building…')),
      );
}
