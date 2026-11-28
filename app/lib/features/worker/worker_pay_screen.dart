import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/l10n/app_localizations.dart';
import '../../core/tokens.dart';
import '../../models/enums.dart';
import '../../models/lot.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

/// Workers cannot read payments (RLS), and lines are not filtered per person,
/// so this shows a read-only section-wide count of recent output plus a pay note.
class WorkerPayScreen extends ConsumerWidget {
  const WorkerPayScreen({super.key});

  // role -> (timestamp key written on completion, pieces accessor)
  static (String, int Function(LotLine))? _spec(String? role) => switch (role) {
        'stitching' => ('2', (x) => x.q2),
        'qc' => ('3', (x) => x.q2),
        'trimming' => ('4', (x) => x.q3),
        'packing' => ('5', (x) => x.q4),
        _ => null,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final roles = ref.watch(profileProvider).valueOrNull?.roles ?? const <AppRole>[];
    final specs =
        roles.map((r) => _spec(r.db)).whereType<(String, int Function(LotLine))>().toList();
    final lots = ref.watch(lotsProvider).valueOrNull ?? const [];

    var pieces = 0;
    var jobs = 0;
    if (specs.isNotEmpty) {
      final cutoff = DateTime.now().subtract(const Duration(days: 7));
      for (final lot in lots) {
        final lines = ref.watch(lotLinesProvider(lot.id)).valueOrNull ?? const <LotLine>[];
        for (final x in lines) {
          for (final spec in specs) {
            final t = DateTime.tryParse('${x.ts[spec.$1] ?? ''}');
            if (t != null && t.isAfter(cutoff)) {
              pieces += spec.$2(x);
              jobs++;
            }
          }
        }
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.myPay)),
      body: ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          if (specs.isNotEmpty) ...[
            StatTile(
              icon: Icons.check_circle_outline,
              label: "Your section's recent output: last 7 days ($jobs jobs)",
              value: '$pieces',
              color: AppColors.success,
            ),
            const VGap(Gap.md),
          ],
          const AppCard(
            child: Row(
              children: [
                Icon(Icons.account_balance_wallet_outlined),
                HGap(Gap.md),
                Expanded(child: Text('Your pay is calculated and managed by the admin.')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
