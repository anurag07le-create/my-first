import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'package:my_first/core/format.dart';
import 'package:my_first/core/i18n.dart';
import 'package:my_first/core/stages.dart';
import 'package:my_first/core/tokens.dart';
import 'package:my_first/data/storage_repo.dart';
import 'package:my_first/features/common/photo_field.dart';
import 'package:my_first/features/common/supa_image.dart';
import 'package:my_first/features/common/widgets.dart';
import 'package:my_first/models/enums.dart';
import 'package:my_first/models/lot.dart';
import 'package:my_first/models/outside_work.dart';
import 'package:my_first/models/worker.dart';
import 'package:my_first/providers/providers.dart';

/// Compact money format: no decimals when whole, else two.
String _money(num n) {
  final r = (n * 100).round() / 100;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(2);
}

enum _Tab { cutting, outside, stitching, qc, trimming, packing }

String _tabLabel(BuildContext context, _Tab t) => switch (t) {
      _Tab.cutting => tr(context, 'Cutting'),
      _Tab.outside => tr(context, 'Outside work'),
      _Tab.stitching => tr(context, 'Stitching'),
      _Tab.qc => tr(context, 'QC'),
      _Tab.trimming => tr(context, 'Trimming'),
      _Tab.packing => tr(context, 'Packing'),
    };

class LotDetailScreen extends ConsumerStatefulWidget {
  final String lotId;
  const LotDetailScreen({super.key, required this.lotId});

  @override
  ConsumerState<LotDetailScreen> createState() => _LotDetailScreenState();
}

class _LotDetailScreenState extends ConsumerState<LotDetailScreen> {
  _Tab _tab = _Tab.stitching;
  GarmentType _garment = GarmentType.top;
  final _invoiceCtrl = TextEditingController();
  bool _invoiceInit = false;
  bool _sharing = false;
  bool _sharingJob = false;
  bool _sharingChallan = false;

  @override
  void dispose() {
    _invoiceCtrl.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() fn, {String? ok}) async {
    try {
      await fn();
      ref.invalidate(duesProvider);
      if (ok != null && mounted) showSnack(context, ok);
    } catch (e) {
      if (mounted) showSnack(context, 'Something went wrong: $e', error: true);
    }
  }

  List<Worker> _workersFor(WorkType t) {
    final ws = ref.watch(workersProvider).valueOrNull ?? const <Worker>[];
    return ws.where((w) => w.isActive && w.types.contains(t)).toList();
  }

  String _name(String? id) =>
      id == null ? '' : (ref.read(workerMapProvider)[id]?.fullName ?? '');
  String _alterNo(String? id) =>
      id == null ? '' : (ref.read(workerMapProvider)[id]?.alterNo ?? '');

  @override
  Widget build(BuildContext context) {
    ref.watch(workersProvider);
    final lotsAsync = ref.watch(lotsProvider);
    final linesAsync = ref.watch(lotLinesProvider(widget.lotId));
    final groupsAsync = ref.watch(lotGroupsProvider(widget.lotId));

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Lot'))),
      body: lotsAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e'),
        data: (lots) {
          final lot = lots.where((l) => l.id == widget.lotId).firstOrNull;
          if (lot == null) {
            return EmptyState(title: tr(context, 'Lot not found'));
          }
          if (linesAsync.isLoading || groupsAsync.isLoading) {
            if (!linesAsync.hasValue || !groupsAsync.hasValue) return const LoadingView();
          }
          if (linesAsync.hasError) return ErrorView(message: '${linesAsync.error}');
          if (groupsAsync.hasError) return ErrorView(message: '${groupsAsync.error}');
          final lines = [...(linesAsync.valueOrNull ?? const <LotLine>[])]
            ..sort((a, b) => a.idx.compareTo(b.idx));
          final groups = [...(groupsAsync.valueOrNull ?? const <LotGroup>[])]
            ..sort((a, b) => a.idx.compareTo(b.idx));
          if (!_invoiceInit) {
            _invoiceCtrl.text = lot.invoiceNo ?? '';
            _invoiceInit = true;
          }
          return _body(lot, lines, groups);
        },
      ),
    );
  }

  Widget _sampleCard(Lot lot) {
    final prof = ref.watch(profileProvider).valueOrNull;
    final canUpload = (prof?.isAdmin ?? false) || (prof?.allRoles.contains(AppRole.cutting) ?? false);
    final canApprove = prof?.isSampleApprover ?? false;
    final approved = lot.sampleApproved;
    final hasPhoto = (lot.samplePhotoUrl ?? '').isNotEmpty;
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(tr(context, 'Sample approval'), style: const TextStyle(fontWeight: FontWeight.w800)),
          StatusPill(approved ? tr(context, 'Approved') : tr(context, 'Pending'),
              fg: approved ? AppColors.success : AppColors.warning,
              bg: (approved ? AppColors.success : AppColors.warning).withValues(alpha: 0.14)),
        ]),
        if (!approved) ...[
          const VGap(Gap.xs),
          Text(tr(context, 'This lot cannot enter stitching until the sample is approved.'),
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
        ],
        const VGap(Gap.sm),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (hasPhoto) ...[
            SupaImage(bucket: 'lot-photos', path: lot.samplePhotoUrl!, width: 72, height: 72, radius: 8),
            const HGap(Gap.md),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (approved && lot.sampleAt != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('${tr(context, 'Approved on')} ${dateOnly(lot.sampleAt)}',
                      style: const TextStyle(color: AppColors.success, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              if (!approved && (lot.sampleNote ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('${tr(context, 'Sent back')}: ${lot.sampleNote}',
                      style: const TextStyle(color: AppColors.danger, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: [
                if (canUpload)
                  OutlinedButton.icon(
                    onPressed: () => _pickSample(lot.id),
                    icon: Icon(hasPhoto ? Icons.edit_outlined : Icons.add_a_photo_outlined, size: 18),
                    label: Text(hasPhoto ? tr(context, 'Change sample photo') : tr(context, 'Upload sample photo')),
                  ),
                if (canApprove && hasPhoto && !approved)
                  FilledButton.icon(
                    onPressed: () => _run(() => ref.read(lotsRepo).approveSample(lot.id), ok: tr(context, 'Sample approved')),
                    icon: const Icon(Icons.check, size: 18),
                    label: Text(tr(context, 'Approve sample')),
                  ),
                if (canApprove && hasPhoto && !approved)
                  OutlinedButton.icon(
                    onPressed: () => _disapproveSample(lot.id),
                    icon: const Icon(Icons.close, size: 18),
                    label: Text(tr(context, 'Disapprove')),
                  ),
                if (canApprove && approved)
                  TextButton.icon(
                    onPressed: () => _disapproveSample(lot.id),
                    icon: const Icon(Icons.undo, size: 18),
                    label: Text(tr(context, 'Send back')),
                  ),
              ]),
              if (!hasPhoto && !canUpload)
                Text(tr(context, 'Waiting for the cutting sample photo.'),
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
            ]),
          ),
        ]),
      ]),
    );
  }

  Future<void> _disapproveSample(String lotId) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr(d, 'Disapprove sample')),
        content: TextField(
          controller: note,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(labelText: tr(d, 'Reason / remarks'), hintText: tr(d, 'What should be changed?'), border: const OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(d, true),
            child: Text(tr(d, 'Send back')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _run(() => ref.read(lotsRepo).rejectSample(lotId, note: note.text.trim()), ok: tr(context, 'Sample sent back'));
    }
    note.dispose();
  }

  Future<void> _pickSample(String lotId) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(tr(context, 'Take a photo')), onTap: () => Navigator.pop(context, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: Text(tr(context, 'Choose from gallery')), onTap: () => Navigator.pop(context, ImageSource.gallery)),
        ]),
      ),
    );
    if (source == null) return;
    final x = await ImagePicker().pickImage(source: source, maxWidth: 1280, maxHeight: 1280, imageQuality: 65);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    await _run(() => ref.read(lotsRepo).setSamplePhoto(lotId, bytes), ok: tr(context, 'Sample photo uploaded'));
  }

  Widget _body(Lot lot, List<LotLine> lines, List<LotGroup> groups) {
    final readOnly = ref.watch(profileProvider).valueOrNull?.readOnly ?? false;
    // Split the per-size lists into Top / Bottom tabs when the lot has both.
    final types = {for (final g in groups) g.type};
    final showGarmentTabs = types.length > 1;
    final garment =
        showGarmentTabs ? _garment : (types.isEmpty ? GarmentType.top : types.first);
    final stageGroups =
        showGarmentTabs ? groups.where((g) => g.type == garment).toList() : groups;
    return ListView(
      padding: const EdgeInsets.all(Gap.lg),
      children: [
        _header(lot, lines),
        if (lot.sampleRequired) ...[
          const VGap(Gap.md),
          _sampleCard(lot),
        ],
        const VGap(Gap.lg),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<_Tab>(
            showSelectedIcon: false,
            segments: [
              for (final t in _Tab.values)
                ButtonSegment(value: t, label: Text(_tabLabel(context, t))),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
        ),
        if (showGarmentTabs && _tab != _Tab.outside) ...[
          const VGap(Gap.sm),
          _garmentToggle(),
        ],
        const VGap(Gap.md),
        ..._stageContent(lot, lines, stageGroups),
        // Lot-management sections live on the Cutting (overview) tab only,
        // so rates/billing/activity don't repeat under every stage tab.
        if (_tab == _Tab.cutting) ...[
          // Money (rates, billing) and deletion are hidden from read-only viewers.
          if (!readOnly) ...[
            SectionTitle(tr(context, 'Rates')),
            _RatesCard(key: ValueKey('rates-${lot.id}'), lot: lot, onSave: (r) => _run(() => ref.read(lotsRepo).setRates(lot.id, r), ok: tr(context, 'Rates saved'))),
          ],
          SectionTitle(tr(context, 'Lot slip')),
          _slip(lot, lines, groups),
          if (!readOnly) ...[
            SectionTitle(tr(context, 'Billing & closing')),
            _billing(lot, lines),
          ],
          SectionTitle(tr(context, 'Activity')),
          _activity(),
          if (!readOnly) ...[
            const VGap(Gap.xl),
            _deleteButton(lot),
          ],
        ],
        const VGap(Gap.xl),
      ],
    );
  }

  // ----------------------------------------------------------- garment tabs
  Widget _garmentToggle() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SegmentedButton<GarmentType>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(value: GarmentType.top, label: Text(tr(context, 'Top'))),
          ButtonSegment(value: GarmentType.pant, label: Text(tr(context, 'Bottom'))),
        ],
        selected: {_garment},
        onSelectionChanged: (s) => setState(() => _garment = s.first),
      ),
    );
  }

  // ---------------------------------------------------------------- header
  Widget _header(Lot lot, List<LotLine> lines) {
    final total = lines.fold<int>(0, (a, x) => a + x.effectiveQty);
    final packed = lines.where((x) => x.stage == Stage.packed).fold<int>(0, (a, x) => a + x.currentQty);
    final master = _name(lot.masterId);
    final masterNo = _alterNo(lot.masterId);
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SupaImage(
            bucket: StorageRepo.lotBucket,
            path: lot.photoUrl,
            height: 160,
            width: double.infinity,
          ),
          const VGap(Gap.md),
          Row(
            children: [
              Expanded(
                child: Text('Lot ${lotLabel(lot.lotNo)}',
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              ),
              if (lot.isClosed)
                StatusPill(tr(context, 'Closed'), fg: AppColors.success, bg: AppColors.successBg),
            ],
          ),
          const VGap(Gap.sm),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.xs,
            children: [
              if (lot.challanNo.isNotEmpty) Chip(label: Text('Challan ${lot.challanNo}')),
              if (lot.designNo.isNotEmpty) Chip(label: Text('Design ${lot.designNo}')),
              for (final c in lot.colours) Chip(label: Text(c)),
            ],
          ),
          if (master.isNotEmpty) ...[
            const VGap(Gap.xs),
            Text('cut by $master${masterNo.isNotEmpty ? '  ·  #$masterNo' : ''}',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          ],
          const VGap(Gap.md),
          Text('$packed of $total pieces packed', style: theme.textTheme.bodyMedium),
          const VGap(Gap.xs),
          LinearProgressIndicator(
            value: total == 0 ? 0 : (packed / total).clamp(0.0, 1.0),
            minHeight: 8,
            borderRadius: BorderRadius.circular(Radii.pill),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------- stage panels
  List<Widget> _stageContent(Lot lot, List<LotLine> lines, List<LotGroup> groups) {
    switch (_tab) {
      case _Tab.cutting:
        return _cutting(lines, groups);
      case _Tab.outside:
        final ro = ref.watch(profileProvider).valueOrNull?.readOnly ?? false;
        return [const VGap(Gap.sm), _outsideWork(lot, ro)];
      case _Tab.stitching:
        return _stitching(lines, groups);
      case _Tab.qc:
        return _qc(lines, groups);
      case _Tab.trimming:
        return _trimming(lines, groups);
      case _Tab.packing:
        return _packing(lines, groups);
    }
  }

  String _label(LotGroup g, LotLine x) => '${g.colour} ${g.type.label} , ${x.size}';

  List<LotLine> _linesOf(List<LotLine> lines, LotGroup g) =>
      lines.where((x) => x.groupId == g.id).toList();

  List<Widget> _cutting(List<LotLine> lines, List<LotGroup> groups) {
    if (groups.isEmpty) return [EmptyState(title: tr(context, 'No groups in this lot'))];
    return [
      for (final g in groups)
        Padding(
          padding: const EdgeInsets.only(bottom: Gap.sm),
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('${g.colour} ${g.type.label}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    ),
                    Text('${_linesOf(lines, g).fold<int>(0, (a, x) => a + x.qty)} pcs',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
                const VGap(Gap.sm),
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.xs,
                  children: [
                    for (final x in _linesOf(lines, g)) Chip(label: Text('${x.size}: ${x.qty}')),
                  ],
                ),
              ],
            ),
          ),
        ),
    ];
  }

  String? _photoOf(LotLine x) {
    for (final k in const ['5', '4', '2']) {
      final p = x.photos[k];
      if (p is String && p.isNotEmpty) return p;
    }
    return null;
  }

  Widget _lineCard({Key? key, required String title, required int stage, String? subtitle, LotLine? line, required List<Widget> actions}) {
    final photo = line == null ? null : _photoOf(line);
    return Padding(
      key: key,
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
                StageChip(stage),
              ],
            ),
            if (subtitle != null && subtitle.isNotEmpty) ...[
              const VGap(Gap.xs),
              Text(subtitle, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
            if (photo != null) ...[
              const VGap(Gap.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: SupaImage(bucket: StorageRepo.lotBucket, path: photo, width: 44, height: 44),
              ),
            ],
            if (actions.isNotEmpty) const VGap(Gap.sm),
            ...actions,
          ],
        ),
      ),
    );
  }

  Widget _workerDropdown({
    required String hint,
    required List<Worker> workers,
    required void Function(String id) onPick,
  }) {
    if (workers.isEmpty) {
      return Text(tr(context, 'No workers available for this job. Add one in Workers.'),
          style: TextStyle(color: Theme.of(context).colorScheme.error));
    }
    return DropdownButtonFormField<String>(
      isExpanded: true,
      decoration: InputDecoration(labelText: hint, border: const OutlineInputBorder()),
      items: [
        for (final w in workers) DropdownMenuItem(value: w.id, child: Text(w.fullName)),
      ],
      onChanged: (v) {
        if (v != null) onPick(v);
      },
    );
  }

  Widget _bigButton(String text, VoidCallback? onPressed, {bool outlined = false, IconData? icon}) {
    final child = Text(tr(context, text)); // callers pass English literals
    final style = const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48)));
    return SizedBox(
      width: double.infinity,
      child: outlined
          ? OutlinedButton.icon(
              style: style, onPressed: onPressed, icon: Icon(icon ?? Icons.undo), label: child)
          : FilledButton.icon(
              style: style, onPressed: onPressed, icon: Icon(icon ?? Icons.check), label: child),
    );
  }

  Widget _receiveToggle({
    Key? key,
    required String buttonText,
    required int max,
    required LotLine x,
    required String label,
  }) {
    final repo = ref.read(lotsRepo);
    return _ReceiveSection(
      key: key,
      buttonText: buttonText,
      max: max,
      onSubmit: (q, r) => _run(() => repo.recordReceived(x, q, r, label),
          ok: tr(context, 'Submitted for approval')),
    );
  }

  /// A submitted-but-unapproved line: admin approves (counts + advances) or rejects.
  Widget _pendingBox(LotLine x, String label) {
    final repo = ref.read(lotsRepo);
    final reason = (x.pendingReason ?? '').isNotEmpty ? ' · ${x.pendingReason}' : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(Gap.sm),
          decoration: BoxDecoration(
            color: AppColors.warning.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(children: [
            const Icon(Icons.hourglass_top, color: AppColors.warning, size: 18),
            const HGap(Gap.sm),
            Expanded(
              child: Builder(builder: (_) {
                final who = _name(switch (x.stage) {
                  1 => x.jobberId,
                  2 => x.qcBy,
                  3 => x.trimmerId,
                  4 => x.packerId,
                  _ => null,
                });
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (who.isNotEmpty)
                    Text('${tr(context, 'Submitted by')} $who',
                        style: const TextStyle(
                            color: AppColors.warning, fontWeight: FontWeight.w700, fontSize: 12)),
                  Text('${x.pendingQty} ${tr(context, 'pcs')}$reason',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ]);
              }),
            ),
          ]),
        ),
        const VGap(Gap.sm),
        Row(children: [
          Expanded(
            child: _bigButton('Approve',
                () => _run(() => repo.approvePending(x, label), ok: tr(context, 'Submission approved')),
                icon: Icons.check),
          ),
          const HGap(Gap.sm),
          Expanded(
            child: _bigButton('Reject',
                () => _run(() => repo.rejectPending(x, label), ok: tr(context, 'Submission rejected')),
                outlined: true, icon: Icons.close),
          ),
        ]),
      ],
    );
  }

  Future<void> _splitSize(LotLine x, String label, List<Worker> workers) async {
    final shares = await showDialog<List<({String jobberId, int pieces})>>(
      context: context,
      builder: (_) => _SplitDialog(title: label, total: x.qty, workers: workers),
    );
    if (shares == null || !mounted) return;
    await _run(() => ref.read(lotsRepo).splitLine(x, shares), ok: tr(context, 'Split done'));
  }

  List<Widget> _stitching(List<LotLine> lines, List<LotGroup> groups) {
    final repo = ref.read(lotsRepo);
    final out = <Widget>[];
    // Only large lots may split one size across several jobbers.
    final canSplit = lines.fold<int>(0, (a, x) => a + x.qty) > 400;
    for (final g in groups) {
      final gl = _linesOf(lines, g);
      if (gl.isEmpty) continue;
      final workers = _workersFor(g.type == GarmentType.top ? WorkType.top : WorkType.pant);
      out.add(Padding(
        padding: const EdgeInsets.only(top: Gap.sm, bottom: Gap.sm),
        child: Text('${g.colour} ${g.type.label}',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      ));
      final pending = gl.where((x) => x.stage == Stage.pending).toList();
      if (g.type == GarmentType.pant && pending.length > 1) {
        out.add(Padding(
          padding: const EdgeInsets.only(bottom: Gap.sm),
          child: _workerDropdown(
            hint: 'Assign one jobber to all ${pending.length} pending sizes',
            workers: workers,
            onPick: (id) => _run(() async {
              for (final x in pending) {
                await repo.assignStitch(x, id, _label(g, x));
              }
            }, ok: tr(context, 'Assigned')),
          ),
        ));
      }
      for (final x in gl) {
        final label = _label(g, x);
        final actions = <Widget>[];
        if (x.stage == Stage.pending) {
          actions.add(_workerDropdown(
            hint: tr(context, 'Assign jobber'),
            workers: workers,
            onPick: (id) => _run(() => repo.assignStitch(x, id, label), ok: tr(context, 'Assigned')),
          ));
          if (canSplit && x.qty > 1 && workers.length > 1) {
            actions.add(const VGap(Gap.sm));
            actions.add(_bigButton('Split across jobbers', () => _splitSize(x, label, workers),
                outlined: true, icon: Icons.call_split));
          }
        } else if (x.stage == Stage.stitching) {
          if (x.isPending) {
            actions.add(_pendingBox(x, label));
          } else {
            actions.add(_receiveToggle(
              key: ValueKey('recv-${x.id}'),
              buttonText: 'Stitching done, enter pieces', // translated in _ReceiveSection
              max: x.qty,
              x: x,
              label: label,
            ));
            actions.add(const VGap(Gap.sm));
            actions.add(_bigButton('Change jobber', () => _run(() => repo.changeJobber(x, label)), outlined: true));
          }
        }
        out.add(_lineCard(
          key: ValueKey(x.id),
          title: '${x.size}  ·  ${x.qty} pcs',
          stage: x.stage,
          subtitle: x.jobberId != null ? 'Jobber: ${_name(x.jobberId)}' : null,
          line: x,
          actions: actions,
        ));
      }
    }
    return out.isEmpty ? [EmptyState(title: tr(context, 'Nothing to show'))] : out;
  }

  List<Widget> _qc(List<LotLine> lines, List<LotGroup> groups) {
    final repo = ref.read(lotsRepo);
    final out = <Widget>[];
    for (final g in groups) {
      for (final x in _linesOf(lines, g).where((x) => x.stage == Stage.qc)) {
        final label = _label(g, x);
        out.add(_lineCard(
          key: ValueKey(x.id),
          title: '${g.colour} ${g.type.label} , ${x.size}  ·  ${x.q2} pcs',
          stage: x.stage,
          subtitle: x.jobberId != null ? 'Jobber: ${_name(x.jobberId)}' : null,
          line: x,
          actions: [
            if (x.isPending)
              _pendingBox(x, label)
            else
              _bigButton('QC approved', () => _run(() => repo.qcApprove(x, label), ok: tr(context, 'QC approved'))),
          ],
        ));
      }
    }
    return out.isEmpty
        ? [EmptyState(icon: Icons.verified_outlined, title: tr(context, 'No lines waiting for QC'))]
        : out;
  }

  List<Widget> _trimming(List<LotLine> lines, List<LotGroup> groups) {
    final repo = ref.read(lotsRepo);
    final workers = _workersFor(WorkType.trim);
    final out = <Widget>[];
    for (final g in groups) {
      for (final x in _linesOf(lines, g).where((x) => x.stage == Stage.trimming)) {
        final label = _label(g, x);
        final actions = <Widget>[];
        if (x.trimmerId == null) {
          actions.add(_workerDropdown(
            hint: tr(context, 'Assign trimmer'),
            workers: workers,
            onPick: (id) => _run(() => repo.assignWorker(x, 'trimmer_id', id, label), ok: tr(context, 'Assigned')),
          ));
        } else if (x.isPending) {
          actions.add(_pendingBox(x, label));
        } else {
          actions.add(_receiveToggle(
            key: ValueKey('recv-${x.id}'),
            buttonText: 'Trimming done, enter pieces',
            max: x.q2,
            x: x,
            label: label,
          ));
          actions.add(const VGap(Gap.sm));
          actions.add(_bigButton('Change trimmer',
              () => _run(() => repo.changeWorker(x, 'trimmer_id', label)),
              outlined: true));
        }
        out.add(_lineCard(
          key: ValueKey(x.id),
          title: '${g.colour} ${g.type.label} , ${x.size}  ·  ${x.q2} pcs',
          stage: x.stage,
          subtitle: x.trimmerId != null ? 'Trimmer: ${_name(x.trimmerId)}' : null,
          line: x,
          actions: actions,
        ));
      }
    }
    return out.isEmpty
        ? [EmptyState(icon: Icons.content_cut, title: tr(context, 'No lines at trimming'))]
        : out;
  }

  List<Widget> _packing(List<LotLine> lines, List<LotGroup> groups) {
    final repo = ref.read(lotsRepo);
    final workers = _workersFor(WorkType.iron);
    final out = <Widget>[];
    for (final g in groups) {
      for (final x in _linesOf(lines, g).where((x) => x.stage == Stage.ironing)) {
        final label = _label(g, x);
        final actions = <Widget>[];
        if (x.packerId == null) {
          actions.add(_workerDropdown(
            hint: tr(context, 'Assign packer'),
            workers: workers,
            onPick: (id) => _run(() => repo.assignWorker(x, 'packer_id', id, label), ok: tr(context, 'Assigned')),
          ));
        } else if (x.isPending) {
          actions.add(_pendingBox(x, label));
        } else {
          actions.add(_receiveToggle(
            key: ValueKey('recv-${x.id}'),
            buttonText: 'Ironing done, enter pieces',
            max: x.q3,
            x: x,
            label: label,
          ));
          actions.add(const VGap(Gap.sm));
          actions.add(_bigButton('Change packer',
              () => _run(() => repo.changeWorker(x, 'packer_id', label)),
              outlined: true));
        }
        out.add(_lineCard(
          key: ValueKey(x.id),
          title: '${g.colour} ${g.type.label} , ${x.size}  ·  ${x.q3} pcs',
          stage: x.stage,
          subtitle: x.packerId != null ? 'Packer: ${_name(x.packerId)}' : null,
          line: x,
          actions: actions,
        ));
      }
    }
    return out.isEmpty
        ? [EmptyState(icon: Icons.inventory_2_outlined, title: tr(context, 'No lines at packing'))]
        : out;
  }

  // -------------------------------------------------------- slip + PDF bill
  Widget _slip(Lot lot, List<LotLine> lines, List<LotGroup> groups) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _pdfButton('Share bill (PDF)', _sharing, () => _shareBill(lot, lines, groups)),
          const VGap(Gap.sm),
          _pdfButton('Share job card (PDF)', _sharingJob, () => _shareJobCard(lot, lines, groups)),
          const VGap(Gap.sm),
          _pdfButton('Share challan (PDF)', _sharingChallan, () => _shareChallan(lot, lines, groups)),
        ],
      ),
    );
  }

  Widget _pdfButton(String text, bool busy, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
        onPressed: busy ? null : onTap,
        icon: busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.picture_as_pdf_outlined),
        label: Text(tr(context, text)),
      ),
    );
  }

  pw.Widget _pdfKv(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Row(children: [
          pw.SizedBox(width: 90, child: pw.Text(k, style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
          pw.Expanded(child: pw.Text(v)),
        ]),
      );

  pw.Widget _pdfCell(String t, {bool bold = false, pw.TextAlign align = pw.TextAlign.left}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: pw.Text(t,
            textAlign: align,
            style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
      );

  Future<void> _sharePdf(pw.Document doc, String name) async {
    final Uint8List bytes = await doc.save();
    await Share.shareXFiles(
      [XFile.fromData(bytes, mimeType: 'application/pdf', name: name)],
      fileNameOverrides: [name],
    );
  }

  Future<void> _shareJobCard(Lot lot, List<LotLine> lines, List<LotGroup> groups) async {
    setState(() => _sharingJob = true);
    try {
      final label = lotLabel(lot.lotNo);
      final master = _name(lot.masterId);
      final rows = <List<String>>[];
      for (final g in groups) {
        final gl = _linesOf(lines, g);
        final pcs = gl.fold<int>(0, (a, x) => a + x.qty);
        rows.add([
          '${g.colour} ${g.type.label}',
          gl.map((x) => '${x.size}: ${x.qty}').join(', '),
          '$pcs',
        ]);
      }
      final doc = pw.Document();
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('My First', style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold)),
            pw.Text('Job Card', style: const pw.TextStyle(fontSize: 14)),
            pw.Divider(),
            pw.SizedBox(height: 8),
            _pdfKv('Lot no', label),
            _pdfKv('Challan', lot.challanNo),
            _pdfKv('Design', lot.designNo),
            _pdfKv('Colours', lot.colours.join(', ')),
            _pdfKv('Cutting master', master),
            pw.SizedBox(height: 16),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey600),
              columnWidths: {
                0: const pw.FlexColumnWidth(3),
                1: const pw.FlexColumnWidth(4),
                2: const pw.FlexColumnWidth(1.5),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                  children: [
                    _pdfCell('Group', bold: true),
                    _pdfCell('Size : pieces', bold: true),
                    _pdfCell('Total', bold: true, align: pw.TextAlign.right),
                  ],
                ),
                for (final r in rows)
                  pw.TableRow(children: [
                    _pdfCell(r[0]),
                    _pdfCell(r[1]),
                    _pdfCell(r[2], align: pw.TextAlign.right),
                  ]),
              ],
            ),
            pw.Spacer(),
            pw.Text('Jobber name: ____________________________'),
            pw.SizedBox(height: 24),
            pw.Text('Signature: ____________________________'),
          ],
        ),
      ));
      await _sharePdf(doc, 'jobcard-$label.pdf');
    } catch (e) {
      if (mounted) showSnack(context, 'Could not share job card: $e', error: true);
    } finally {
      if (mounted) setState(() => _sharingJob = false);
    }
  }

  Future<void> _shareChallan(Lot lot, List<LotLine> lines, List<LotGroup> groups) async {
    setState(() => _sharingChallan = true);
    try {
      final label = lotLabel(lot.lotNo);
      final packed = lines.where((x) => x.stage == Stage.packed).fold<int>(0, (a, x) => a + x.currentQty);
      final invoice = (lot.invoiceNo ?? '').trim();
      final date = dateOnly(lot.invoicedAt ?? DateTime.now());
      final outwork = await ref.read(outsideWorkRepo).forLot(lot.id);
      final doc = pw.Document();
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('My First', style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold)),
            pw.Text('Delivery Challan', style: const pw.TextStyle(fontSize: 14)),
            pw.Divider(),
            pw.SizedBox(height: 8),
            _pdfKv('Lot no', label),
            _pdfKv('Design', lot.designNo),
            _pdfKv('Colours', lot.colours.join(', ')),
            _pdfKv('Packed pieces', '$packed'),
            _pdfKv('Invoice no', invoice.isEmpty ? '-' : invoice),
            _pdfKv('Date', date),
            if (outwork.isNotEmpty) ...[
              pw.SizedBox(height: 16),
              pw.Text('Outside / handwork',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13)),
              pw.SizedBox(height: 6),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey600),
                columnWidths: {
                  0: const pw.FlexColumnWidth(3),
                  1: const pw.FlexColumnWidth(3),
                  2: const pw.FlexColumnWidth(1.6),
                  3: const pw.FlexColumnWidth(1.6),
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                    children: [
                      _pdfCell('Party', bold: true),
                      _pdfCell('Work', bold: true),
                      _pdfCell('Given', bold: true, align: pw.TextAlign.right),
                      _pdfCell('Received', bold: true, align: pw.TextAlign.right),
                    ],
                  ),
                  for (final w in outwork)
                    pw.TableRow(children: [
                      _pdfCell(w.party),
                      _pdfCell(w.workType),
                      _pdfCell('${w.givenTotal}', align: pw.TextAlign.right),
                      _pdfCell(w.isReceived ? '${w.receivedTotal}' : '-', align: pw.TextAlign.right),
                    ]),
                ],
              ),
            ],
            pw.Spacer(),
            pw.Text('Received by: ____________________________'),
          ],
        ),
      ));
      await _sharePdf(doc, 'challan-$label.pdf');
    } catch (e) {
      if (mounted) showSnack(context, 'Could not share challan: $e', error: true);
    } finally {
      if (mounted) setState(() => _sharingChallan = false);
    }
  }

  Future<void> _shareBill(Lot lot, List<LotLine> lines, List<LotGroup> groups) async {
    setState(() => _sharing = true);
    try {
      final label = lotLabel(lot.lotNo);
      final master = _name(lot.masterId);
      final rows = <List<String>>[];
      var totalPcs = 0;
      for (final g in groups) {
        final gl = _linesOf(lines, g);
        final pcs = gl.where((x) => x.stage == Stage.packed).fold<int>(0, (a, x) => a + x.currentQty);
        totalPcs += pcs;
        rows.add(['${g.colour} ${g.type.label}', gl.map((x) => x.size).join(', '), '$pcs']);
      }
      final invoice = (lot.invoiceNo ?? '').trim();
      final date = dateOnly(lot.invoicedAt ?? DateTime.now());

      pw.Widget kv(String k, String v) => pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.Row(children: [
              pw.SizedBox(width: 90, child: pw.Text(k, style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
              pw.Expanded(child: pw.Text(v)),
            ]),
          );
      pw.Widget cell(String t, {bool bold = false, pw.TextAlign align = pw.TextAlign.left}) => pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            child: pw.Text(t,
                textAlign: align,
                style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          );

      final doc = pw.Document();
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('My First', style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold)),
            pw.Text('Bill / Invoice', style: const pw.TextStyle(fontSize: 14)),
            pw.Divider(),
            pw.SizedBox(height: 8),
            kv('Invoice no', invoice.isEmpty ? '-' : invoice),
            kv('Date', date),
            kv('Lot no', label),
            kv('Challan', lot.challanNo),
            kv('Design', lot.designNo),
            kv('Colours', lot.colours.join(', ')),
            kv('Master', master),
            pw.SizedBox(height: 16),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey600),
              columnWidths: {
                0: const pw.FlexColumnWidth(3),
                1: const pw.FlexColumnWidth(3),
                2: const pw.FlexColumnWidth(1.5),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                  children: [
                    cell('Group', bold: true),
                    cell('Sizes', bold: true),
                    cell('Pieces', bold: true, align: pw.TextAlign.right),
                  ],
                ),
                for (final r in rows)
                  pw.TableRow(children: [
                    cell(r[0]),
                    cell(r[1]),
                    cell(r[2], align: pw.TextAlign.right),
                  ]),
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    cell('TOTAL', bold: true),
                    cell(''),
                    cell('$totalPcs', bold: true, align: pw.TextAlign.right),
                  ],
                ),
              ],
            ),
            pw.Spacer(),
            pw.Center(child: pw.Text('Thank you')),
          ],
        ),
      ));
      final Uint8List bytes = await doc.save();
      final name = 'bill-$label.pdf';
      await Share.shareXFiles(
        [XFile.fromData(bytes, mimeType: 'application/pdf', name: name)],
        fileNameOverrides: [name],
      );
    } catch (e) {
      if (mounted) showSnack(context, 'Could not share bill: $e', error: true);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  // --------------------------------------------------------------- billing
  Widget _billing(Lot lot, List<LotLine> lines) {
    final allPacked = lines.isNotEmpty && lines.every((x) => x.stage == Stage.packed);
    final hasInvoice = (lot.invoiceNo ?? '').trim().isNotEmpty;
    final canClose = allPacked && hasInvoice && !lot.isClosed;
    final remaining = lines.where((x) => x.stage != Stage.packed).length;
    final blockers = <String>[
      if (!allPacked) lines.isEmpty ? tr(context, 'The lot has no lines.') : '$remaining line(s) are not packed yet.',
      if (!hasInvoice) tr(context, 'Save an invoice number first.'),
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _invoiceCtrl,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: tr(context, 'Invoice number'), border: const OutlineInputBorder()),
          ),
          const VGap(Gap.sm),
          _bigButton('Save invoice', () {
            final v = _invoiceCtrl.text.trim();
            if (v.isEmpty) {
              showSnack(context, tr(context, 'Enter an invoice number'), error: true);
              return;
            }
            _run(() => ref.read(lotsRepo).saveInvoice(lot.id, v), ok: tr(context, 'Invoice saved'));
          }, icon: Icons.receipt_long_outlined),
          const VGap(Gap.md),
          if (lot.isClosed)
            Text(tr(context, 'This lot is closed.'), style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w700))
          else ...[
            if (!canClose)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.sm),
                child: Text('Cannot close yet: ${blockers.join(' ')}',
                    style: const TextStyle(color: AppColors.warning)),
              ),
            _bigButton('Close lot', canClose ? () => _run(() => ref.read(lotsRepo).close(lot.id), ok: tr(context, 'Lot closed')) : null,
                icon: Icons.lock_outline),
          ],
        ],
      ),
    );
  }

  // ----------------------------------------------------------- outside work
  Widget _outsideWork(Lot lot, bool readOnly) {
    final async = ref.watch(lotOutsideWorkProvider(lot.id));
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          async.when(
            loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: Gap.sm), child: LinearProgressIndicator()),
            error: (e, _) => Text('$e'),
            data: (list) => list.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                    child: Text(tr(context, 'No outside / handwork sent yet.'),
                        style: TextStyle(color: scheme.onSurfaceVariant)),
                  )
                : Column(children: [for (final w in list) _outsideWorkTile(lot, w, readOnly)]),
          ),
          if (!readOnly) ...[
            const VGap(Gap.sm),
            _bigButton('Add outside work', () => _addOutsideWork(lot),
                outlined: true, icon: Icons.add),
          ],
        ],
      ),
    );
  }

  String _piecesByColour(Map<String, int> m) =>
      m.entries.where((e) => e.value > 0).map((e) => '${e.key}: ${e.value}').join(', ');

  Widget _outsideWorkTile(Lot lot, OutsideWork w, bool readOnly) {
    final scheme = Theme.of(context).colorScheme;
    final title = [w.party, if (w.workType.isNotEmpty) w.workType]
        .where((s) => s.isNotEmpty)
        .join('  ·  ');
    return Container(
      margin: const EdgeInsets.only(bottom: Gap.sm),
      padding: const EdgeInsets.all(Gap.sm),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
                child: Text(title.isEmpty ? tr(context, 'Outside work') : title,
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            if (w.isReceived)
              StatusPill(tr(context, 'Received'), fg: AppColors.success, bg: AppColors.successBg)
            else
              StatusPill(tr(context, 'Out'),
                  fg: AppColors.warning, bg: AppColors.warning.withValues(alpha: 0.14)),
          ]),
          const VGap(Gap.xs),
          Text('${tr(context, 'Given')}: ${_piecesByColour(w.given)}  (${w.givenTotal})',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
          if (w.isReceived)
            Text('${tr(context, 'Received')}: ${_piecesByColour(w.received)}  (${w.receivedTotal})',
                style: const TextStyle(color: AppColors.success, fontSize: 13)),
          Text(
            [
              if (w.rate != null) '${tr(context, 'Rate')}: ₹${_money(w.rate!)}',
              if (w.dateOut != null) dateOnly(w.dateOut),
            ].join('  ·  '),
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
          if ((w.note ?? '').isNotEmpty)
            Text(w.note!, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
          if (!readOnly && !w.isReceived) ...[
            const VGap(Gap.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => _receiveOutsideWork(lot, w),
                icon: const Icon(Icons.inventory_2_outlined, size: 18),
                label: Text(tr(context, 'Receive back')),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _addOutsideWork(Lot lot) async {
    final data = await showDialog<_OutsideWorkDraft>(
      context: context,
      builder: (_) => _OutsideWorkDialog(colours: lot.colours),
    );
    if (data == null || !mounted) return;
    await _run(
      () => ref.read(outsideWorkRepo).create(
            lotId: lot.id,
            party: data.party,
            workType: data.workType,
            given: data.given,
            rate: data.rate,
            note: data.note,
            dateOut: data.date,
          ),
      ok: tr(context, 'Outside work added'),
    );
  }

  Future<void> _receiveOutsideWork(Lot lot, OutsideWork w) async {
    final received = await showDialog<Map<String, int>>(
      context: context,
      builder: (_) => _ReceiveBackDialog(colours: lot.colours, given: w.given),
    );
    if (received == null || !mounted) return;
    await _run(() => ref.read(outsideWorkRepo).receiveBack(w.id, received),
        ok: tr(context, 'Received'));
  }

  // -------------------------------------------------------------- activity
  Widget _activity() {
    final ev = ref.watch(lotActivityProvider(widget.lotId));
    return AppCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(tr(context, 'Activity log')),
        children: ev.when(
          loading: () => const [Padding(padding: EdgeInsets.all(Gap.lg), child: LinearProgressIndicator())],
          error: (e, _) => [Padding(padding: const EdgeInsets.all(Gap.lg), child: Text('$e'))],
          data: (list) => list.isEmpty
              ? [Padding(padding: const EdgeInsets.all(Gap.lg), child: Text(tr(context, 'No activity yet')))]
              : [
                  for (final e in list)
                    ListTile(
                      dense: true,
                      title: Text(e.event),
                      subtitle: Text(dateShort(e.createdAt)),
                    ),
                ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- delete
  Widget _deleteButton(Lot lot) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: AppColors.danger,
        side: const BorderSide(color: AppColors.danger),
      ),
      icon: const Icon(Icons.delete_outline),
      label: Text(tr(context, 'Delete lot')),
      onPressed: () async {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Delete lot ${lotLabel(lot.lotNo)}?'),
            content: Text(tr(ctx, 'This permanently removes the lot, its lines and its history. This cannot be undone.')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(ctx, 'Cancel'))),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tr(ctx, 'Delete')),
              ),
            ],
          ),
        );
        if (ok != true) return;
        try {
          await ref.read(lotsRepo).deleteLot(lot.id);
          if (mounted) Navigator.pop(context);
        } catch (e) {
          if (mounted) showSnack(context, 'Could not delete: $e', error: true);
        }
      },
    );
  }
}

/// Divides one size between two or more jobbers. Pops the shares on Save.
class _SplitDialog extends StatefulWidget {
  final String title;
  final int total;
  final List<Worker> workers;
  const _SplitDialog({required this.title, required this.total, required this.workers});

  @override
  State<_SplitDialog> createState() => _SplitDialogState();
}

class _SplitRow {
  String? jobberId;
  final pieces = TextEditingController();
  int get count => int.tryParse(pieces.text.trim()) ?? 0;
}

class _SplitDialogState extends State<_SplitDialog> {
  final List<_SplitRow> _rows = [_SplitRow(), _SplitRow()];
  // Removed rows keep their controllers until the dialog is disposed.
  final List<_SplitRow> _removed = [];

  @override
  void dispose() {
    for (final r in [..._rows, ..._removed]) {
      r.pieces.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sum = _rows.fold<int>(0, (a, r) => a + r.count);
    final remaining = widget.total - sum;
    final picked = [for (final r in _rows) if (r.jobberId != null) r.jobberId!];
    final repeated = picked.toSet().length != picked.length;
    final valid = _rows.length >= 2 &&
        picked.length == _rows.length &&
        !repeated &&
        _rows.every((r) => r.count > 0) &&
        remaining == 0;
    return AlertDialog(
      title: Text('${tr(context, 'Split across jobbers')}\n${widget.title}'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final r in _rows)
                Padding(
                  key: ObjectKey(r),
                  padding: const EdgeInsets.only(top: Gap.sm),
                  child: Row(children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: r.jobberId,
                        decoration: InputDecoration(labelText: tr(context, 'Jobber'), border: const OutlineInputBorder()),
                        items: [
                          for (final w in widget.workers) DropdownMenuItem(value: w.id, child: Text(w.fullName)),
                        ],
                        onChanged: (v) => setState(() => r.jobberId = v),
                      ),
                    ),
                    const HGap(Gap.sm),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: r.pieces,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(labelText: tr(context, 'Pieces'), border: const OutlineInputBorder()),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    if (_rows.length > 2)
                      IconButton(
                        tooltip: tr(context, 'Remove'),
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          _rows.remove(r);
                          _removed.add(r);
                        }),
                      ),
                  ]),
                ),
              const VGap(Gap.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _rows.length < widget.workers.length ? () => setState(() => _rows.add(_SplitRow())) : null,
                  icon: const Icon(Icons.add),
                  label: Text(tr(context, 'Add jobber')),
                ),
              ),
              Text(
                '${tr(context, 'Total')}: $sum / ${widget.total}  ·  ${tr(context, 'Remaining')}: $remaining',
                style: TextStyle(
                    fontWeight: FontWeight.w700, color: remaining == 0 ? AppColors.success : AppColors.warning),
              ),
              if (repeated)
                Text(tr(context, 'Choose a different jobber for each share.'),
                    style: const TextStyle(color: AppColors.danger)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Cancel'))),
        FilledButton(
          onPressed: valid
              ? () => Navigator.pop(context, [for (final r in _rows) (jobberId: r.jobberId!, pieces: r.count)])
              : null,
          child: Text(tr(context, 'Save')),
        ),
      ],
    );
  }
}

/// Button that expands into an inline "pieces received" form.
class _ReceiveSection extends StatefulWidget {
  final String buttonText;
  final int max;
  final Future<void> Function(int qty, String? reason) onSubmit;
  const _ReceiveSection({super.key, required this.buttonText, required this.max, required this.onSubmit});

  @override
  State<_ReceiveSection> createState() => _ReceiveSectionState();
}

class _ReceiveSectionState extends State<_ReceiveSection> {
  bool _open = false;
  late final TextEditingController _qty = TextEditingController(text: '${widget.max}');
  final _reason = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _qty.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final q = int.tryParse(_qty.text.trim());
    if (q == null || q < 0) {
      setState(() => _error = tr(context, 'Enter the pieces received'));
      return;
    }
    final reason = _reason.text.trim();
    if (q != widget.max && reason.isEmpty) {
      setState(() => _error = tr(context,
          q < widget.max ? 'Please give a reason for the missing pieces' : 'Please give a reason for the extra pieces'));
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    await widget.onSubmit(q, q != widget.max ? reason : null);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_open) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
          icon: const Icon(Icons.check),
          label: Text(tr(context, widget.buttonText)),
          onPressed: () => setState(() => _open = true),
        ),
      );
    }
    final q = int.tryParse(_qty.text.trim());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _qty,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'Pieces received (expected ${widget.max})',
            border: const OutlineInputBorder(),
            errorText: _error,
          ),
          onChanged: (_) => setState(() => _error = null),
        ),
        if (q != null && q != widget.max) ...[
          const VGap(Gap.sm),
          TextField(
            controller: _reason,
            decoration: InputDecoration(
                labelText: tr(context, q < widget.max ? 'Reason for fewer pieces' : 'Reason for extra pieces'),
                border: const OutlineInputBorder()),
            onChanged: (_) => setState(() => _error = null),
          ),
        ],
        const VGap(Gap.sm),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
                onPressed: _busy ? null : () => setState(() => _open = false),
                child: Text(tr(context, 'Cancel')),
              ),
            ),
            const HGap(Gap.sm),
            Expanded(
              child: FilledButton(
                style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(tr(context, 'Save')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Grid of rate fields: cut/stitch/trim/iron x top/pant (keys like `cut_top`).
class _RatesCard extends StatefulWidget {
  final Lot lot;
  final void Function(Map<String, num> rates) onSave;
  const _RatesCard({super.key, required this.lot, required this.onSave});

  @override
  State<_RatesCard> createState() => _RatesCardState();
}

class _RatesCardState extends State<_RatesCard> {
  static const _depts = ['cut', 'stitch', 'trim', 'iron'];
  static const _garments = ['top', 'pant'];
  final Map<String, TextEditingController> _c = {};

  @override
  void initState() {
    super.initState();
    for (final d in _depts) {
      for (final g in _garments) {
        final v = widget.lot.rates['${d}_$g'];
        _c['${d}_$g'] = TextEditingController(text: v == null || v == 0 ? '' : '$v');
      }
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final rates = <String, num>{...widget.lot.rates};
    for (final e in _c.entries) {
      final t = e.value.text.trim();
      if (t.isEmpty) {
        rates.remove(e.key);
      } else {
        final n = num.tryParse(t);
        if (n != null) rates[e.key] = n;
      }
    }
    widget.onSave(rates);
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(width: 72),
              for (final g in _garments)
                Expanded(
                  child: Center(
                    child: Text(g == 'top' ? tr(context, 'Top (Rs/pc)') : tr(context, 'Pant (Rs/pc)'),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
            ],
          ),
          for (final d in _depts)
            Padding(
              padding: const EdgeInsets.only(top: Gap.sm),
              child: Row(
                children: [
                  SizedBox(width: 72, child: Text(d[0].toUpperCase() + d.substring(1))),
                  for (final g in _garments)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: TextField(
                          controller: _c['${d}_$g'],
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                          decoration: const InputDecoration(
                            isDense: true,
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                          ),
                          onSubmitted: (_) => _save(),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const VGap(Gap.md),
          FilledButton.icon(
            style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size.fromHeight(48))),
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: Text(tr(context, 'Save rates')),
          ),
        ],
      ),
    );
  }
}

/// Draft returned by the "Add outside work" dialog.
class _OutsideWorkDraft {
  final String party;
  final String workType;
  final Map<String, int> given;
  final num? rate;
  final String? note;
  final DateTime? date;
  _OutsideWorkDraft({
    required this.party,
    required this.workType,
    required this.given,
    this.rate,
    this.note,
    this.date,
  });
}

/// Form to send pieces out for embroidery / handwork / outside work.
class _OutsideWorkDialog extends StatefulWidget {
  final List<String> colours;
  const _OutsideWorkDialog({required this.colours});
  @override
  State<_OutsideWorkDialog> createState() => _OutsideWorkDialogState();
}

class _OutsideWorkDialogState extends State<_OutsideWorkDialog> {
  final _party = TextEditingController();
  final _workType = TextEditingController();
  final _rate = TextEditingController();
  final _note = TextEditingController();
  late final Map<String, TextEditingController> _qty = {
    for (final c in widget.colours) c: TextEditingController(),
  };
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _party.dispose();
    _workType.dispose();
    _rate.dispose();
    _note.dispose();
    for (final c in _qty.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final given = {
      for (final e in _qty.entries) e.key: int.tryParse(e.value.text.trim()) ?? 0,
    };
    final total = given.values.fold<int>(0, (a, b) => a + b);
    final valid = _party.text.trim().isNotEmpty && total > 0;
    return AlertDialog(
      title: Text(tr(context, 'Add outside work')),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _party,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                    labelText: tr(context, 'Jobber / party name'),
                    border: const OutlineInputBorder()),
                onChanged: (_) => setState(() {}),
              ),
              const VGap(Gap.sm),
              TextField(
                controller: _workType,
                decoration: InputDecoration(
                    labelText: tr(context, 'Work type (optional)'),
                    hintText: tr(context, 'Embroidery, handwork, computer…'),
                    border: const OutlineInputBorder()),
              ),
              const VGap(Gap.md),
              Text(tr(context, 'Pieces given, per colour'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              for (final c in widget.colours)
                Padding(
                  padding: const EdgeInsets.only(top: Gap.xs),
                  child: Row(children: [
                    Expanded(flex: 2, child: Text(c)),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _qty[c],
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(
                            labelText: tr(context, 'Pieces'),
                            border: const OutlineInputBorder(),
                            isDense: true),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ]),
                ),
              const VGap(Gap.md),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                    decoration: InputDecoration(
                        labelText: tr(context, 'Rate (optional)'),
                        border: const OutlineInputBorder()),
                  ),
                ),
                const HGap(Gap.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (d != null) setState(() => _date = d);
                    },
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text(dateOnly(_date)),
                  ),
                ),
              ]),
              const VGap(Gap.sm),
              TextField(
                controller: _note,
                decoration: InputDecoration(
                    labelText: tr(context, 'Note (optional)'), border: const OutlineInputBorder()),
              ),
              const VGap(Gap.sm),
              Text('${tr(context, 'Total')}: $total',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Cancel'))),
        FilledButton(
          onPressed: valid
              ? () => Navigator.pop(
                    context,
                    _OutsideWorkDraft(
                      party: _party.text.trim(),
                      workType: _workType.text.trim(),
                      given: {for (final e in given.entries) if (e.value > 0) e.key: e.value},
                      rate: num.tryParse(_rate.text.trim()),
                      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
                      date: _date,
                    ),
                  )
              : null,
          child: Text(tr(context, 'Save')),
        ),
      ],
    );
  }
}

/// Enter the pieces returned (per colour) for an outside-work challan.
class _ReceiveBackDialog extends StatefulWidget {
  final List<String> colours;
  final Map<String, int> given;
  const _ReceiveBackDialog({required this.colours, required this.given});
  @override
  State<_ReceiveBackDialog> createState() => _ReceiveBackDialogState();
}

class _ReceiveBackDialogState extends State<_ReceiveBackDialog> {
  late final Map<String, TextEditingController> _qty = {
    for (final c in widget.colours)
      c: TextEditingController(text: '${widget.given[c] ?? 0}'),
  };

  @override
  void dispose() {
    for (final c in _qty.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final received = {
      for (final e in _qty.entries) e.key: int.tryParse(e.value.text.trim()) ?? 0,
    };
    final total = received.values.fold<int>(0, (a, b) => a + b);
    return AlertDialog(
      title: Text(tr(context, 'Receive back')),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr(context, 'Pieces received, per colour'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              for (final c in widget.colours)
                Padding(
                  padding: const EdgeInsets.only(top: Gap.xs),
                  child: Row(children: [
                    Expanded(
                        flex: 2, child: Text('$c  (${tr(context, 'of')} ${widget.given[c] ?? 0})')),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _qty[c],
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration:
                            const InputDecoration(border: OutlineInputBorder(), isDense: true),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ]),
                ),
              const VGap(Gap.sm),
              Text('${tr(context, 'Total')}: $total',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'Cancel'))),
        FilledButton(
          onPressed: () => Navigator.pop(
              context, {for (final e in received.entries) if (e.value > 0) e.key: e.value}),
          child: Text(tr(context, 'Save')),
        ),
      ],
    );
  }
}
