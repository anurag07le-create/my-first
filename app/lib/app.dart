import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme.dart';
import 'features/auth/auth_gate.dart';
import 'l10n/app_localizations.dart';
import 'providers/providers.dart';

class MyFirstApp extends ConsumerWidget {
  const MyFirstApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(profileProvider).valueOrNull?.language ?? 'en';
    return MaterialApp(
      title: 'My First',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      locale: Locale(lang),
      localizationsDelegates: L.localizationsDelegates,
      supportedLocales: L.supportedLocales,
      home: const AuthGate(),
    );
  }
}
