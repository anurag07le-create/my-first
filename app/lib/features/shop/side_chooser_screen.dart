import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/tokens.dart';
import '../../providers/providers.dart';

/// Shown after login to a person who can use both sides: pick Shop or Factory.
class SideChooserScreen extends ConsumerWidget {
  const SideChooserScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prof = ref.watch(profileProvider).valueOrNull;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Gap.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const VGap(Gap.xl),
              Text(tr(context, 'Welcome'),
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant)),
              const VGap(Gap.xs),
              Text(prof?.fullName.isNotEmpty == true ? prof!.fullName : tr(context, 'Choose a section'),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const VGap(Gap.xl),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _SideCard(
                      title: tr(context, 'Factory'),
                      subtitle: tr(context, 'Lots, stitching, team & pay'),
                      icon: Icons.precision_manufacturing_outlined,
                      gradient: AppColors.brand,
                      onTap: () => ref.read(sideProvider.notifier).state = 'factory',
                    ),
                    const VGap(Gap.lg),
                    _SideCard(
                      title: tr(context, 'Shop'),
                      subtitle: tr(context, 'Raw material: stock, inward & challans'),
                      icon: Icons.storefront_outlined,
                      gradient: AppColors.mintG,
                      onTap: () => ref.read(sideProvider.notifier).state = 'shop',
                    ),
                    if (prof?.canHandwork ?? false) ...[
                      const VGap(Gap.lg),
                      _SideCard(
                        title: tr(context, 'Add-on work'),
                        subtitle: tr(context, 'Outside / jobber work on challans'),
                        icon: Icons.back_hand_outlined,
                        gradient: AppColors.brand,
                        onTap: () => ref.read(sideProvider.notifier).state = 'handwork',
                      ),
                    ],
                  ],
                ),
              ),
              Center(
                child: TextButton.icon(
                  onPressed: () => ref.read(authRepo).signOut(),
                  icon: const Icon(Icons.logout, size: 18),
                  label: Text(tr(context, 'Sign out')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Gradient gradient;
  final VoidCallback onTap;
  const _SideCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(Radii.xl),
        boxShadow: softShadow(context),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Radii.xl),
          child: Padding(
            padding: const EdgeInsets.all(Gap.xl),
            child: Row(
              children: [
                Icon(icon, color: Colors.white, size: 44),
                const HGap(Gap.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                      const VGap(2),
                      Text(subtitle,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14)),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, color: Colors.white70, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
