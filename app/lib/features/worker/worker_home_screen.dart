import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/l10n/app_localizations.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../data/storage_repo.dart';
import '../../models/enums.dart';
import '../../models/lot.dart';
import '../../models/worker.dart';
import '../../providers/providers.dart';
import '../admin/new_lot_screen.dart';
import '../common/supa_image.dart';
import '../common/widgets.dart';

/// Pieces currently at the line for its stage.
int _piecesAt(LotLine x) => switch (x.stage) {
      1 => x.qty,
      2 => x.q2,
      3 => x.q2,
      4 => x.q3,
      _ => x.currentQty,
    };

/// The worker a line is currently assigned to, at its jobber stage (null if
/// unassigned). A jobber only sees the lines assigned to them.
String? _assigneeAt(LotLine x) => switch (x.stage) {
      1 => x.jobberId, // stitching
      3 => x.trimmerId, // trimming
      4 => x.packerId, // packing
      _ => null,
    };

String _lineLabel(Lot lot, LotLine x, LotGroup? g) {
  final what = g == null ? '' : ' · ${g.colour} ${g.type.label}';
  return 'Lot ${lotLabel(lot.lotNo)}$what · ${x.size}';
}

class _Job {
  final Lot lot;
  final LotLine line;
  final LotGroup? group;
  const _Job(this.lot, this.line, this.group);
  String get label => _lineLabel(lot, line, group);
}

class _TabDef {
  final String label;
  final Widget body;
  const _TabDef(this.label, this.body);
}

/// The worker / team-member home. It shows one tab per access the person holds:
/// a jobber stage (do the work), QC, an incharge stage (assign + approve), and
/// "New lot" for the cutting/create-lots access.
class WorkerHomeScreen extends ConsumerWidget {
  const WorkerHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final profile = ref.watch(profileProvider).valueOrNull;
    final roles = profile?.roles ?? const <AppRole>[];

    final tabs = <_TabDef>[];
    // jobber stages (do the work). Packing is a shared pool — every packing
    // worker sees the whole lot and self-submits; other stages stay per-worker.
    for (final r in roles.where((r) => r.isJobber)) {
      final body = r == AppRole.packing ? const _PackingPool() : _JobberList(stage: r.jobberStage!);
      tabs.add(_TabDef(r.label, body));
    }
    // QC
    if (roles.contains(AppRole.qc)) {
      tabs.add(_TabDef(tr(context, 'QC'), const _QcList()));
    }
    // incharge stages (assign + approve)
    for (final r in roles.where((r) => r.isIncharge)) {
      tabs.add(_TabDef(r.label, _InchargeView(role: r)));
    }
    // create lots
    if (roles.contains(AppRole.cutting)) {
      tabs.add(_TabDef(tr(context, 'New lot'), const _CreateLotView()));
    }

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(roles.isEmpty ? l.myWork : roles.map((r) => r.label).join(' · ')),
        if ((profile?.fullName ?? '').isNotEmpty)
          Text(profile!.fullName, style: Theme.of(context).textTheme.bodySmall),
      ],
    );

    if (tabs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: title, toolbarHeight: 64),
        body: EmptyState(icon: Icons.check_circle_outline, title: l.nothingWaiting),
      );
    }
    if (tabs.length == 1) {
      return Scaffold(
        appBar: AppBar(title: title, toolbarHeight: 64),
        body: tabs.first.body,
      );
    }
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: title,
          toolbarHeight: 64,
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final t in tabs) Tab(text: t.label)],
          ),
        ),
        body: TabBarView(children: [for (final t in tabs) t.body]),
      ),
    );
  }
}

/// Collect open-lot lines at the given stages, newest lot first.
List<_Job> _collect(WidgetRef ref, List<Lot> lots, Set<int> stages) {
  final jobs = <_Job>[];
  for (final lot in lots.where((x) => !x.isClosed)) {
    final lines = ref.watch(lotLinesProvider(lot.id)).valueOrNull ?? const <LotLine>[];
    final groups = ref.watch(lotGroupsProvider(lot.id)).valueOrNull ?? const <LotGroup>[];
    final gm = {for (final g in groups) g.id: g};
    for (final x in lines.where((x) => stages.contains(x.stage))) {
      jobs.add(_Job(lot, x, gm[x.groupId]));
    }
  }
  return jobs;
}

// ---------------------------------------------------------------- jobber tab
class _JobberList extends ConsumerWidget {
  final int stage;
  const _JobberList({required this.stage});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final myIdAsync = ref.watch(myWorkerIdProvider);
    final lots = ref.watch(lotsProvider).valueOrNull ?? const [];
    // Show only the lines assigned to THIS worker at this stage, never everyone's.
    final myId = myIdAsync.valueOrNull;
    if (myIdAsync.isLoading && myId == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final jobs = myId == null
        ? const <_Job>[]
        : _collect(ref, lots, {stage}).where((j) => _assigneeAt(j.line) == myId).toList();
    if (jobs.isEmpty) {
      return EmptyState(icon: Icons.check_circle_outline, title: l.nothingWaiting);
    }
    return ListView(
      padding: const EdgeInsets.all(Gap.lg),
      children: [
        for (final j in jobs) ...[_JobCard(job: j), const VGap(Gap.md)],
      ],
    );
  }
}

class _JobCard extends ConsumerWidget {
  final _Job job;
  const _JobCard({required this.job});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final pcs = _piecesAt(job.line);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (job.lot.photoUrl.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SupaImage(
                  bucket: StorageRepo.lotBucket, path: job.lot.photoUrl, height: 130, width: double.infinity),
            ),
            const VGap(Gap.sm),
          ],
          Text(job.label, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const VGap(Gap.xs),
          Text('$pcs ${l.pieces}',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const VGap(Gap.md),
          if (job.line.isPending)
            const _WaitingPill()
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: Gap.sm),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.visibility_outlined, size: 18, color: AppColors.primary),
                const HGap(Gap.sm),
                Flexible(
                  child: Text(tr(context, 'Your manager records this when done'),
                      style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}

class _WaitingPill extends StatelessWidget {
  const _WaitingPill();
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.hourglass_top, color: AppColors.warning, size: 18),
        const HGap(Gap.sm),
        Flexible(
          child: Text(tr(context, 'Submitted — waiting for approval'),
              style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------- QC tab
class _QcList extends ConsumerWidget {
  const _QcList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final lots = ref.watch(lotsProvider).valueOrNull ?? const [];
    final jobs = _collect(ref, lots, {2});
    if (jobs.isEmpty) {
      return EmptyState(icon: Icons.verified_outlined, title: l.nothingWaiting);
    }
    return ListView(
      padding: const EdgeInsets.all(Gap.lg),
      children: [
        for (final j in jobs) ...[_QcCard(job: j), const VGap(Gap.md)],
      ],
    );
  }
}

class _QcCard extends ConsumerWidget {
  final _Job job;
  const _QcCard({required this.job});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (job.lot.photoUrl.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SupaImage(
                  bucket: StorageRepo.lotBucket, path: job.lot.photoUrl, height: 130, width: double.infinity),
            ),
            const VGap(Gap.sm),
          ],
          Text(job.label, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const VGap(Gap.xs),
          Text('${_piecesAt(job.line)} ${l.pieces}',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const VGap(Gap.md),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              icon: const Icon(Icons.verified_outlined),
              label: Text(tr(context, 'QC pass'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              onPressed: () => _pass(context, ref),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pass(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(lotsRepo);
    try {
      final wid = await repo.ensureMyWorker();
      await repo.qcApprove(job.line, job.label, workerId: wid);
      ref.invalidate(duesProvider);
      if (context.mounted) showSnack(context, tr(context, 'QC approved'));
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }
}

// -------------------------------------------------------------- incharge tab
class _InchargeView extends ConsumerWidget {
  final AppRole role; // stitch_incharge / trim_incharge / pack_incharge
  const _InchargeView({required this.role});

  Set<int> get _stages => role == AppRole.stitch_incharge ? {0, 1} : {role.inchargeStage!};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lots = ref.watch(lotsProvider).valueOrNull ?? const <Lot>[];
    final items = <Widget>[];
    // Grouped like the admin's section: lot header, then by colour/garment.
    for (final lot in lots.where((l) => !l.isClosed)) {
      final lines = ref.watch(lotLinesProvider(lot.id)).valueOrNull ?? const <LotLine>[];
      final relevant = lines.where((x) => _stages.contains(x.stage)).toList();
      if (relevant.isEmpty) continue;
      final groups = ref.watch(lotGroupsProvider(lot.id)).valueOrNull ?? const <LotGroup>[];
      items.add(_LotHeaderCard(lot: lot));
      for (final g in groups) {
        final gl = relevant.where((x) => x.groupId == g.id).toList();
        if (gl.isEmpty) continue;
        items.add(Padding(
          padding: const EdgeInsets.only(top: Gap.sm, bottom: Gap.xs),
          child: Text('${g.colour} ${g.type.label}',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        ));
        for (final x in gl) {
          items.add(_InchargeLine(lot: lot, line: x, group: g, role: role));
          items.add(const VGap(Gap.sm));
        }
      }
      items.add(const VGap(Gap.lg));
    }
    if (items.isEmpty) {
      return EmptyState(icon: Icons.assignment_outlined, title: tr(context, 'Nothing to assign or approve'));
    }
    return ListView(padding: const EdgeInsets.all(Gap.lg), children: items);
  }
}

/// Lot header (photo + number + challan + colours) above a manager's lines.
class _LotHeaderCard extends StatelessWidget {
  final Lot lot;
  const _LotHeaderCard({required this.lot});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(Gap.md),
      child: Row(children: [
        if (lot.photoUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SupaImage(bucket: StorageRepo.lotBucket, path: lot.photoUrl, width: 60, height: 60),
          ),
          const HGap(Gap.md),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Lot ${lotLabel(lot.lotNo)}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            Text(
              [
                if (lot.challanNo.isNotEmpty) 'Challan ${lot.challanNo}',
                if (lot.colours.isNotEmpty) lot.colours.join(', '),
              ].join(' · '),
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _InchargeLine extends ConsumerWidget {
  final Lot lot;
  final LotLine line;
  final LotGroup group;
  final AppRole role;
  const _InchargeLine({required this.lot, required this.line, required this.group, required this.role});

  WorkType _type() {
    if (role == AppRole.stitch_incharge) {
      return group.type == GarmentType.pant ? WorkType.pant : WorkType.top;
    }
    return role == AppRole.trim_incharge ? WorkType.trim : WorkType.iron;
  }

  String _field() => role == AppRole.trim_incharge ? 'trimmer_id' : 'packer_id';
  String _label() => '${group.colour} ${group.type.label} , ${line.size}';

  String? _assignedId() {
    if (role == AppRole.stitch_incharge) return line.stage >= 1 ? line.jobberId : null;
    return role == AppRole.trim_incharge ? line.trimmerId : line.packerId;
  }

  Future<void> _do(BuildContext context, WidgetRef ref, Future<void> Function() fn, String ok) async {
    try {
      await fn();
      ref.invalidate(duesProvider);
      if (context.mounted) showSnack(context, ok);
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }

  /// Manager records the assigned worker's completed pieces (worker is view-only).
  Future<void> _receive(BuildContext context, WidgetRef ref) async {
    final result = await showModalBottomSheet<(int, String?)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReceiveSheet(max: _piecesAt(line), title: _label()),
    );
    if (result == null) return;
    await _do(context, ref, () => ref.read(lotsRepo).managerReceive(line, result.$1, result.$2, _label()),
        tr(context, 'Received'));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final repo = ref.read(lotsRepo);
    final workers = (ref.watch(workersProvider).valueOrNull ?? const <Worker>[])
        .where((w) => w.isActive && w.types.contains(_type()))
        .toList();
    final allNames = ref.watch(workerMapProvider);
    final assignedId = _assignedId();

    Widget control;
    if (line.isPending) {
      final reason = (line.pendingReason ?? '').isNotEmpty ? ' · ${line.pendingReason}' : '';
      final who = allNames[assignedId]?.fullName ?? '';
      control = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(Gap.sm),
          decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (who.isNotEmpty)
              Text('${tr(context, 'Submitted by')} $who',
                  style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w700, fontSize: 12)),
            Text('${line.pendingQty} ${tr(context, 'pcs')}$reason',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
        const VGap(Gap.sm),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
              onPressed: () =>
                  _do(context, ref, () => repo.approvePending(line, _label()), tr(context, 'Submission approved')),
              icon: const Icon(Icons.check),
              label: Text(tr(context, 'Approve')),
            ),
          ),
          const HGap(Gap.sm),
          Expanded(
            child: OutlinedButton.icon(
              style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
              onPressed: () =>
                  _do(context, ref, () => repo.rejectPending(line, _label()), tr(context, 'Submission rejected')),
              icon: const Icon(Icons.close),
              label: Text(tr(context, 'Reject')),
            ),
          ),
        ]),
      ]);
    } else if (assignedId == null) {
      control = workers.isEmpty
          ? Text(tr(context, 'No workers available for this job. Add one in Team.'),
              style: TextStyle(color: scheme.error))
          : DropdownButtonFormField<String>(
              isExpanded: true,
              decoration: InputDecoration(labelText: tr(context, 'Assign jobber'), border: const OutlineInputBorder()),
              items: [for (final w in workers) DropdownMenuItem(value: w.id, child: Text(w.fullName))],
              onChanged: (v) {
                if (v == null) return;
                if (role == AppRole.stitch_incharge) {
                  _do(context, ref, () => repo.assignStitch(line, v, _label()), tr(context, 'Assigned'));
                } else {
                  _do(context, ref, () => repo.assignWorker(line, _field(), v, _label()), tr(context, 'Assigned'));
                }
              },
            );
    } else {
      control = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.person, size: 18, color: AppColors.primary),
          const HGap(Gap.sm),
          Expanded(
            child: Text('${tr(context, 'Assigned to')} ${allNames[assignedId]?.fullName ?? '—'}',
                style: TextStyle(color: scheme.onSurfaceVariant)),
          ),
          TextButton(
            onPressed: () => role == AppRole.stitch_incharge
                ? _do(context, ref, () => repo.changeJobber(line, _label()), tr(context, 'Removed'))
                : _do(context, ref, () => repo.changeWorker(line, _field(), _label()), tr(context, 'Removed')),
            child: Text(tr(context, 'Change')),
          ),
        ]),
        const VGap(Gap.xs),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton.icon(
            icon: const Icon(Icons.done_all),
            label: Text(tr(context, 'Done — enter pieces')),
            onPressed: () => _receive(context, ref),
          ),
        ),
      ]);
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${line.size}  ·  ${_piecesAt(line)} ${tr(context, 'pcs')}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const VGap(Gap.sm),
          control,
        ],
      ),
    );
  }
}

// ----------------------------------------------------------- create-lot tab
class _CreateLotView extends ConsumerWidget {
  const _CreateLotView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lots = ref.watch(lotsProvider).valueOrNull ?? const [];
    return ListView(
      padding: const EdgeInsets.all(Gap.lg),
      children: [
        SizedBox(
          height: 54,
          child: FilledButton.icon(
            icon: const Icon(Icons.add),
            label: Text(tr(context, 'New lot'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NewLotScreen())),
          ),
        ),
        const VGap(Gap.lg),
        Text(tr(context, 'Recent lots'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const VGap(Gap.sm),
        for (final lot in lots.take(30)) ...[
          AppCard(
            child: Row(children: [
              const Icon(Icons.content_cut),
              const HGap(Gap.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Lot ${lotLabel(lot.lotNo)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('Design ${lot.designNo} · ${lot.colours.join(', ')}'),
                ]),
              ),
              Text(dateOnly(lot.createdAt)),
            ]),
          ),
          const VGap(Gap.sm),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------- packing pool
/// Shared packing: every packing worker sees the whole lot (all colours/sizes
/// that have reached packing), split into Top / Bottom tabs. Any packing worker
/// enters the pieces they packed for a size and submits for approval — credited
/// to them. A size already submitted is locked until a manager approves it.
class _PackingPool extends ConsumerStatefulWidget {
  const _PackingPool();
  @override
  ConsumerState<_PackingPool> createState() => _PackingPoolState();
}

class _PackingPoolState extends ConsumerState<_PackingPool> {
  GarmentType _garment = GarmentType.top;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final lots = ref.watch(lotsProvider).valueOrNull ?? const <Lot>[];
    final jobs = _collect(ref, lots, {4}); // stage 4 = at packing/ironing
    if (jobs.isEmpty) {
      return EmptyState(icon: Icons.inventory_2_outlined, title: l.nothingWaiting);
    }
    final types = {for (final j in jobs) if (j.group != null) j.group!.type};
    final showTabs = types.length > 1;
    final garment = showTabs ? _garment : (types.isEmpty ? GarmentType.top : types.first);
    final shown = showTabs ? jobs.where((j) => j.group?.type == garment).toList() : jobs;

    // Group the visible sizes by lot, keeping _collect's newest-lot-first order.
    final byLot = <String, List<_Job>>{};
    for (final j in shown) {
      (byLot[j.lot.id] ??= []).add(j);
    }
    final items = <Widget>[];
    for (final entry in byLot.entries) {
      items.add(_LotHeaderCard(lot: entry.value.first.lot));
      items.add(const VGap(Gap.sm));
      for (final j in entry.value) {
        items.add(_PackingLineCard(job: j));
        items.add(const VGap(Gap.sm));
      }
      items.add(const VGap(Gap.md));
    }

    return Column(
      children: [
        if (showTabs)
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, 0),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<GarmentType>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: GarmentType.top, label: Text(tr(context, 'Top'))),
                  ButtonSegment(value: GarmentType.pant, label: Text(tr(context, 'Bottom'))),
                ],
                selected: {_garment},
                onSelectionChanged: (s) => setState(() => _garment = s.first),
              ),
            ),
          ),
        Expanded(
          child: items.isEmpty
              ? EmptyState(icon: Icons.inventory_2_outlined, title: l.nothingWaiting)
              : ListView(padding: const EdgeInsets.all(Gap.lg), children: items),
        ),
      ],
    );
  }
}

class _PackingLineCard extends ConsumerWidget {
  final _Job job;
  const _PackingLineCard({required this.job});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final x = job.line;
    final g = job.group;
    final pcs = _piecesAt(x); // stage 4 -> q3 (trimmed pieces to pack)
    final title = '${g == null ? '' : '${g.colour} ${g.type.label}  ·  '}${x.size}';
    final who = x.isPending ? (ref.watch(workerMapProvider)[x.packerId]?.fullName ?? '') : '';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
            Text('$pcs ${tr(context, 'pcs')}', style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          const VGap(Gap.sm),
          if (x.isPending) ...[
            if (who.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.xs),
                child: Text('${tr(context, 'Packed by')} $who',
                    style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w700, fontSize: 12)),
              ),
            const _WaitingPill(),
          ] else
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                icon: const Icon(Icons.inventory_2_outlined),
                label: Text(tr(context, 'Packing done — enter pieces')),
                onPressed: () => _submit(context, ref),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _submit(BuildContext context, WidgetRef ref) async {
    final result = await showModalBottomSheet<(int, String?)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReceiveSheet(max: _piecesAt(job.line), title: job.label),
    );
    if (result == null) return;
    final repo = ref.read(lotsRepo);
    try {
      final wid = await repo.ensureMyWorker();
      await repo.recordReceived(job.line, result.$1, result.$2, job.label, workerId: wid);
      ref.invalidate(duesProvider);
      if (context.mounted) showSnack(context, tr(context, 'Submitted for approval'));
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }
}

// --------------------------------------------------------- submit-pieces sheet
class _ReceiveSheet extends StatefulWidget {
  final int max;
  final String title;
  const _ReceiveSheet({required this.max, required this.title});
  @override
  State<_ReceiveSheet> createState() => _ReceiveSheetState();
}

class _ReceiveSheetState extends State<_ReceiveSheet> {
  late final TextEditingController _qty = TextEditingController(text: '${widget.max}');
  final TextEditingController _reason = TextEditingController();
  String? _err;

  @override
  void dispose() {
    _qty.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final l = L.of(context);
    final n = int.tryParse(_qty.text.trim());
    if (n == null || n < 0) {
      setState(() => _err = l.piecesReceived);
      return;
    }
    final reason = _reason.text.trim();
    if (n != widget.max && reason.isEmpty) {
      setState(() => _err = l.reasonIfFewer);
      return;
    }
    Navigator.pop(context, (n, n != widget.max ? reason : null));
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final differs = (int.tryParse(_qty.text.trim()) ?? widget.max) != widget.max;
    return Padding(
      padding: EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, MediaQuery.of(context).viewInsets.bottom + Gap.lg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const VGap(Gap.md),
            TextField(
              controller: _qty,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                labelText: '${l.piecesReceived} (${tr(context, 'expected')} ${widget.max})',
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _err = null),
            ),
            if (differs) ...[
              const VGap(Gap.md),
              TextField(
                controller: _reason,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: l.reasonIfFewer, border: const OutlineInputBorder()),
                onChanged: (_) => setState(() => _err = null),
              ),
            ],
            if (_err != null) ...[
              const VGap(Gap.sm),
              Text(_err!, style: const TextStyle(color: AppColors.danger)),
            ],
            const VGap(Gap.lg),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
                  ),
                ),
                const HGap(Gap.md),
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: FilledButton(onPressed: _submit, child: Text(l.save)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
