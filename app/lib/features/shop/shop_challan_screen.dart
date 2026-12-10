import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../data/shop_repo.dart';
import '../../models/shop.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';
import 'challan_pdf.dart';
import 'cut_plan.dart';

class ShopChallanScreen extends ConsumerWidget {
  const ShopChallanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challansA = ref.watch(shopChallansProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Stock challans'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChallanFormScreen())),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'New challan')),
      ),
      body: challansA.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e', onRetry: () => refreshShop(ref)),
        data: (challans) {
          if (challans.isEmpty) {
            return EmptyState(icon: Icons.receipt_long_outlined, title: tr(context, 'No challans yet.'), subtitle: tr(context, 'Tap New challan to hand cloth to a cutting master.'));
          }
          return ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [for (final ch in challans) _ChallanCard(ch), const VGap(80)],
          );
        },
      ),
    );
  }
}

class _ChallanCard extends ConsumerWidget {
  final RawChallan ch;
  const _ChallanCard(this.ch);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobber = ch.isFactory ? tr(context, 'Factory') : (ch.jobber?.name ?? '—');
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('${tr(context, 'Challan')} ${ch.challanNo?.isNotEmpty == true ? ch.challanNo : '–'}', style: const TextStyle(fontWeight: FontWeight.w800)),
              Text('${ch.piecesSent} ${tr(context, 'pcs')}', style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
            const VGap(2),
            Text('${dateOnly(ch.chDate)} · $jobber · ${tr(context, 'Design')} ${ch.designNo?.isNotEmpty == true ? ch.designNo : '–'}',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
            const VGap(4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final l in ch.lines)
                StatusPill('${l.colour.isEmpty ? '' : '${l.colour} · '}${l.pieces} ${tr(context, 'pcs')}',
                    fg: Theme.of(context).colorScheme.onSurfaceVariant, bg: Theme.of(context).colorScheme.surfaceContainerHighest),
            ]),
            const VGap(Gap.sm),
            if (ch.factoryLotNo != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('${tr(context, 'Factory lot')} FL-${ch.factoryLotNo}  ·  ${ch.received ? '${tr(context, 'Received')} ${ch.piecesReceived}/${ch.piecesSent} ${tr(context, 'pcs')}' : tr(context, 'Awaiting goods')}',
                    style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.w600, fontSize: 13)),
              ),
            Wrap(spacing: Gap.sm, children: [
              TextButton.icon(onPressed: () => sharePdf(context, ref, ch), icon: const Icon(Icons.picture_as_pdf_outlined, size: 18), label: Text(tr(context, 'Challan PDF'))),
              if (!ch.isFactory)
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReceiveGoodsScreen(challan: ch))),
                  icon: const Icon(Icons.inventory_2_outlined, size: 18),
                  label: Text(ch.received ? tr(context, 'Edit receipt') : tr(context, 'Receive goods')),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
class ChallanFormScreen extends ConsumerStatefulWidget {
  const ChallanFormScreen({super.key});
  @override
  ConsumerState<ChallanFormScreen> createState() => _ChallanFormScreenState();
}

class _ChallanFormScreenState extends ConsumerState<ChallanFormScreen> {
  String _jobType = 'outside';
  DateTime _date = DateTime.now();
  DateTime? _returnDate;
  final _design = TextEditingController();
  final _challan = TextEditingController();
  final _cutting = TextEditingController(text: 'Shop cutting');
  final _astar = TextEditingController();
  final _length = TextEditingController();
  String? _jobberId;
  String _cat = 'top';
  String? _inwardId; // selected lot group
  final _perPiece = TextEditingController(text: '1.5');
  bool _busy = false;

  @override
  void dispose() {
    _design.dispose();
    _challan.dispose();
    _cutting.dispose();
    _astar.dispose();
    _length.dispose();
    _perPiece.dispose();
    super.dispose();
  }

  /// lots grouped by inward for the chosen category, with remaining balance.
  Map<String, List<RawLot>> _groups(List<RawLot> lots, Map<String, num> bal) {
    final g = <String, List<RawLot>>{};
    for (final lot in lots) {
      if ((lot.fabric?.cat ?? 'top') != _cat) continue;
      final remaining = bal[lot.id] ?? 0;
      if (remaining <= 0.001 && lot.inwardId != _inwardId) continue;
      g.putIfAbsent(lot.inwardId, () => []).add(lot);
    }
    return g;
  }

  Future<void> _save(List<RawLot> group, Map<String, num> bal) async {
    final per = num.tryParse(_perPiece.text.trim()) ?? 0;
    if (per <= 0) {
      showSnack(context, tr(context, 'Enter the metres per piece.'), error: true);
      return;
    }
    if (!_jobType.startsWith('factory') && _jobberId == null) {
      showSnack(context, tr(context, 'Pick a cutting master (jobber) first.'), error: true);
      return;
    }
    final lines = <RawLineDraft>[];
    for (final lot in group) {
      final p = cutPlan(bal[lot.id] ?? 0, per);
      if (p.total < 1) continue;
      lines.add(RawLineDraft(
        rawLotId: lot.id,
        colour: lot.colour,
        cat: _cat,
        metresUsed: p.used,
        metresPerPiece: per,
        sizes: p.sizes,
        pieces: p.total,
        leftM: p.left,
      ));
    }
    if (lines.isEmpty) {
      showSnack(context, tr(context, 'Not enough cloth for even one piece. Lower the metres per piece.'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(shopRepo).createChallan(
            challanNo: _challan.text,
            designNo: _design.text,
            date: _date,
            returnDate: _returnDate,
            jobType: _jobType,
            cuttingType: _jobType == 'factory' ? 'Shop cutting' : _cutting.text,
            jobberId: _jobType == 'factory' ? null : _jobberId,
            topCut: _cat == 'top' ? per : null,
            bottomCut: _cat == 'bottom' ? per : null,
            astar: _astar.text,
            lengthInch: _length.text,
            lines: lines,
          );
      if (!mounted) return;
      refreshShop(ref);
      Navigator.of(context).pop();
      showSnack(context, tr(context, 'Stock challan saved'));
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lots = ref.watch(shopLotsProvider).valueOrNull ?? const [];
    final bal = ref.watch(shopBalancesProvider);
    final jobbers = ref.watch(jobbersProvider).valueOrNull ?? const [];
    final groups = _groups(lots, bal);
    final group = _inwardId == null ? null : groups[_inwardId];
    final per = num.tryParse(_perPiece.text.trim()) ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'New stock challan'))),
      body: ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'outside', label: Text(tr(context, 'Outside Job'))),
              ButtonSegment(value: 'factory', label: Text(tr(context, 'Factory'))),
            ],
            selected: {_jobType},
            onSelectionChanged: (s) => setState(() => _jobType = s.first),
          ),
          const VGap(Gap.md),
          _dateField(context, tr(context, 'Date'), _date, (d) => setState(() => _date = d)),
          _text(_design, tr(context, 'Design number')),
          _text(_challan, tr(context, 'Challan number')),
          _dateField(context, tr(context, 'Return date'), _returnDate, (d) => setState(() => _returnDate = d), optional: true),
          if (_jobType == 'outside') ...[
            _text(_cutting, tr(context, 'Cutting type')),
            const VGap(Gap.xs),
            Text(tr(context, "Jobber's name"), style: _lblStyle(context)),
            const VGap(Gap.xs),
            DropdownButtonFormField<String>(
              value: _jobberId,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              hint: Text(tr(context, 'Select jobber')),
              items: [for (final j in jobbers) DropdownMenuItem(value: j.id, child: Text(j.name))],
              onChanged: (v) => setState(() => _jobberId = v),
            ),
            TextButton.icon(onPressed: _addJobber, icon: const Icon(Icons.add, size: 18), label: Text(tr(context, 'Add jobber'))),
          ] else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.sm),
              child: Text(tr(context, 'Jobber: Factory · Cutting: Shop cutting'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
          _text(_length, tr(context, 'Length in inches (optional)')),
          _text(_astar, tr(context, 'Astar (optional)')),
          const Divider(height: Gap.xl),
          Text(tr(context, 'Category'), style: _lblStyle(context)),
          const VGap(Gap.xs),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'top', label: Text(tr(context, 'Top'))),
              ButtonSegment(value: 'bottom', label: Text(tr(context, 'Bottom'))),
            ],
            selected: {_cat},
            onSelectionChanged: (s) => setState(() {
              _cat = s.first;
              _inwardId = null;
            }),
          ),
          const VGap(Gap.md),
          Text(tr(context, 'Lot'), style: _lblStyle(context)),
          const VGap(Gap.xs),
          DropdownButtonFormField<String>(
            value: _inwardId,
            isExpanded: true,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            hint: Text(tr(context, 'Select lot')),
            items: [
              for (final e in groups.entries)
                DropdownMenuItem(
                  value: e.key,
                  child: Text(_groupLabel(e.value, bal), overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() => _inwardId = v),
          ),
          if (group != null) ...[
            const VGap(Gap.md),
            TextField(
              controller: _perPiece,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: tr(context, 'Metres per piece (same for all colours)'), border: const OutlineInputBorder()),
            ),
            const VGap(Gap.md),
            for (final lot in group) _planRow(context, lot, bal[lot.id] ?? 0, per),
            const VGap(Gap.lg),
            GradientButton(label: tr(context, 'Save stock challan'), busy: _busy, onPressed: _busy ? null : () => _save(group, bal)),
          ],
          const VGap(Gap.xl),
        ],
      ),
    );
  }

  Widget _planRow(BuildContext context, RawLot lot, num balance, num per) {
    final p = cutPlan(balance, per);
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(lot.colour.isEmpty ? tr(context, 'Colour') : lot.colour, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${metres(balance)} m ${tr(context, 'left')}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
          const VGap(4),
          if (per <= 0)
            Text(tr(context, 'Enter the metres per piece.'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))
          else if (p.total < 1)
            Text(tr(context, 'Not enough cloth for one piece.'), style: const TextStyle(color: AppColors.danger))
          else ...[
            Text('M ${p.sizes[0]} · L ${p.sizes[1]} · XL ${p.sizes[2]} · XXL ${p.sizes[3]} = ${p.total} ${tr(context, 'pieces')}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${metres(p.used)} m ${tr(context, 'used')} · ${metres(p.left)} m ${tr(context, 'cloth left')}',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
          ],
        ]),
      ),
    );
  }

  String _groupLabel(List<RawLot> group, Map<String, num> bal) {
    final f = group.first.fabric?.name ?? '';
    final cols = group.map((l) => l.colour).where((c) => c.isNotEmpty).join(' + ');
    final tot = group.fold<num>(0, (a, l) => a + (bal[l.id] ?? 0));
    final bill = group.first.inward?.partyBillNo ?? '–';
    return '$f · $cols · Bill $bill · ${metres(tot)} m';
  }

  Future<void> _addJobber() async {
    final name = TextEditingController();
    final gst = TextEditingController();
    final mob = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: Text(tr(dctx, 'Add jobber')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: tr(dctx, 'Name'))),
          TextField(controller: gst, decoration: InputDecoration(labelText: tr(dctx, 'GST number (optional)'))),
          TextField(controller: mob, decoration: InputDecoration(labelText: tr(dctx, 'Mobile (optional)'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx, false), child: Text(tr(dctx, 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dctx, true), child: Text(tr(dctx, 'Add'))),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      final j = await ref.read(shopRepo).addJobber(name.text.trim(), gst: gst.text, mobile: mob.text);
      if (mounted) setState(() => _jobberId = j.id);
    }
  }

  TextStyle _lblStyle(BuildContext c) => TextStyle(color: Theme.of(c).colorScheme.onSurfaceVariant, fontSize: 13, fontWeight: FontWeight.w600);

  Widget _text(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: Gap.sm),
        child: TextField(controller: c, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder())),
      );

  Widget _dateField(BuildContext context, String label, DateTime? value, ValueChanged<DateTime> onPick, {bool optional = false}) => Padding(
        padding: const EdgeInsets.only(bottom: Gap.sm),
        child: InkWell(
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: value ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));
            if (d != null) onPick(d);
          },
          child: InputDecorator(
            decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
            child: Text(value == null ? (optional ? tr(context, 'Optional') : '') : dateOnly(value)),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
class ReceiveGoodsScreen extends ConsumerStatefulWidget {
  final RawChallan challan;
  const ReceiveGoodsScreen({super.key, required this.challan});
  @override
  ConsumerState<ReceiveGoodsScreen> createState() => _ReceiveGoodsScreenState();
}

class _ReceiveGoodsScreenState extends ConsumerState<ReceiveGoodsScreen> {
  late Map<String, List<int>> _recv;
  DateTime _date = DateTime.now();
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _recv = {for (final l in widget.challan.lines) l.id: (l.recvSizes ?? List<int>.from(l.sizes))};
    if (widget.challan.recvDate != null) _date = widget.challan.recvDate!;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final tot = _recv.values.fold<int>(0, (a, s) => a + s.fold(0, (x, y) => x + y));
    if (tot < 1) {
      showSnack(context, tr(context, 'Enter the pieces received for at least one size.'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(shopRepo).receiveGoods(widget.challan.id, _recv, _date, _note.text);
      if (!mounted) return;
      refreshShop(ref);
      Navigator.of(context).pop();
      showSnack(context, tr(context, 'Goods received. Factory lot created'));
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ch = widget.challan;
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Receive goods from jobber'))),
      body: ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          Text('${tr(context, 'Challan')} ${ch.challanNo ?? '–'} · ${ch.jobber?.name ?? ''} · ${tr(context, 'Design')} ${ch.designNo ?? '–'}',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const VGap(Gap.md),
          InkWell(
            onTap: () async {
              final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
              if (d != null) setState(() => _date = d);
            },
            child: InputDecorator(
              decoration: InputDecoration(labelText: tr(context, 'Date received'), border: const OutlineInputBorder()),
              child: Text(dateOnly(_date)),
            ),
          ),
          const VGap(Gap.md),
          for (final l in ch.lines) _lineEditor(context, l),
          TextButton.icon(
            onPressed: () => setState(() {
              for (final l in ch.lines) {
                _recv[l.id] = List<int>.from(l.sizes);
              }
            }),
            icon: const Icon(Icons.done_all, size: 18),
            label: Text(tr(context, 'Fill complete quantities')),
          ),
          const VGap(Gap.sm),
          TextField(controller: _note, decoration: InputDecoration(labelText: tr(context, 'Note (optional)'), border: const OutlineInputBorder())),
          const VGap(Gap.lg),
          GradientButton(label: tr(context, 'Save received goods'), busy: _busy, onPressed: _busy ? null : _save),
          const VGap(Gap.xl),
        ],
      ),
    );
  }

  Widget _lineEditor(BuildContext context, RawChallanLine l) {
    final sizes = _recv[l.id]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${l.cat == 'top' ? tr(context, 'Top') : tr(context, 'Bottom')} · ${l.colour}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('${tr(context, 'Sent')}: M ${l.sizes[0]} · L ${l.sizes[1]} · XL ${l.sizes[2]} · XXL ${l.sizes[3]} = ${l.pieces} ${tr(context, 'pcs')}',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
          const VGap(Gap.sm),
          Row(children: [
            for (var i = 0; i < 4; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < 3 ? Gap.sm : 0),
                  child: TextFormField(
                    initialValue: '${sizes[i]}',
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: kSizeLabels[i], border: const OutlineInputBorder(), isDense: true),
                    onChanged: (v) => sizes[i] = int.tryParse(v) ?? 0,
                  ),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}
