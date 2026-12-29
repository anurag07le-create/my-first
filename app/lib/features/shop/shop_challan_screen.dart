import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../data/shop_repo.dart';
import '../../models/enums.dart';
import '../../models/shop.dart';
import '../../providers/providers.dart';
import '../common/photo_field.dart';
import '../common/supa_image.dart';
import '../common/widgets.dart';
import 'challan_pdf.dart';
import 'cut_plan.dart';
import 'shop_search_screen.dart';

class ShopChallanScreen extends ConsumerWidget {
  const ShopChallanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challansA = ref.watch(shopChallansProvider);
    final readOnly = ref.watch(profileProvider).valueOrNull?.readOnly ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Stock challans')), actions: [shopSearchButton(context)]),
      floatingActionButton: readOnly
          ? null
          : FloatingActionButton.extended(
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
          final active = challans.where((c) => !c.closed).toList();
          final closed = challans.where((c) => c.closed).toList();
          return ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              if (active.isNotEmpty) SectionTitle('${tr(context, 'Active')} (${active.length})'),
              for (final ch in active) _ChallanCard(ch),
              if (closed.isNotEmpty) SectionTitle('${tr(context, 'Closed')} (${closed.length})'),
              for (final ch in closed) _ChallanCard(ch),
              const VGap(80),
            ],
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
    final isAdmin = ref.watch(profileProvider).valueOrNull?.isAdmin ?? false;
    final canDelete = ref.watch(profileProvider).valueOrNull?.canDeleteShop ?? false;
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
            if (ch.handworkId != null) ...[
              const VGap(4),
              Builder(builder: (context) {
                final matches = (ref.watch(handworkProvider).valueOrNull ?? const [])
                    .where((h) => h.id == ch.handworkId);
                final hw = matches.isEmpty ? null : matches.first;
                final label = hw == null
                    ? tr(context, 'Handwork linked')
                    : '${tr(context, 'Handwork')}: ${hw.designNo.isNotEmpty ? hw.designNo : hw.party}';
                return Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.back_hand_outlined, size: 14, color: Theme.of(context).colorScheme.primary),
                  const HGap(4),
                  Text(label,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                ]);
              }),
            ],
            const VGap(4),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (ch.photoUrl != null && ch.photoUrl!.isNotEmpty) ...[
                SupaImage(bucket: 'lot-photos', path: ch.photoUrl!, width: 48, height: 48, radius: 8),
                const HGap(Gap.sm),
              ],
              Expanded(
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final l in ch.lines)
                    StatusPill('${l.colour.isEmpty ? '' : '${l.colour} · '}${l.pieces} ${tr(context, 'pcs')}',
                        fg: Theme.of(context).colorScheme.onSurfaceVariant, bg: Theme.of(context).colorScheme.surfaceContainerHighest),
                ]),
              ),
            ]),
            const VGap(Gap.sm),
            if (ch.isFactory && ch.lotId == null && !ch.closed)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(tr(context, 'Not sent to factory yet'),
                    style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w600, fontSize: 13)),
              )
            else if (ch.isFactory && ch.lotId != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                    ch.closed
                        ? tr(context, 'Factory lot completed · Closed')
                        : tr(context, 'Sent to Factory as a lot · Open until the lot is completed'),
                    style: TextStyle(
                        color: ch.closed ? AppColors.success : Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
              )
            else if (ch.received)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                    '${tr(context, 'Received')} ${ch.piecesReceived}/${ch.piecesSent} ${tr(context, 'pcs')} · ${ch.closed ? tr(context, 'Closed') : tr(context, 'Open (partial)')}',
                    style: TextStyle(
                        color: ch.closed ? AppColors.success : AppColors.danger,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
              ),
            Wrap(spacing: Gap.sm, children: [
              TextButton.icon(onPressed: () => sharePdf(context, ref, ch), icon: const Icon(Icons.picture_as_pdf_outlined, size: 18), label: Text(tr(context, 'Challan PDF'))),
              if (!ch.isFactory)
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReceiveGoodsScreen(challan: ch))),
                  icon: const Icon(Icons.inventory_2_outlined, size: 18),
                  label: Text(ch.received ? tr(context, 'Edit receipt') : tr(context, 'Receive goods')),
                ),
              if (isAdmin && ch.isFactory && ch.lotId == null && !ch.closed)
                TextButton.icon(
                  onPressed: () => _sendToFactory(context, ref),
                  icon: const Icon(Icons.send_outlined, size: 18),
                  label: Text(tr(context, 'Send to factory')),
                ),
              if (isAdmin)
                TextButton.icon(
                  onPressed: () => _editChallan(context, ref),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(tr(context, 'Edit')),
                ),
              if (canDelete && ch.jobType == 'outside')
                TextButton.icon(
                  onPressed: () => confirmDeleteChallan(context, ref, ch),
                  icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.danger),
                  label: Text(tr(context, 'Delete'), style: const TextStyle(color: AppColors.danger)),
                ),
            ]),
          ],
        ),
      ),
    );
  }

  Future<void> _sendToFactory(BuildContext context, WidgetRef ref) async {
    final sent = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SendToFactoryDialog(challan: ch),
    );
    if (sent == true) {
      refreshShop(ref);
      if (context.mounted) showSnack(context, tr(context, 'Sent to factory — lot created'));
    }
  }

  Future<void> _editChallan(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditChallanScreen(challan: ch)));
  }
}

/// Confirm, then soft-delete an outside challan (shared with the History screen).
Future<void> confirmDeleteChallan(BuildContext context, WidgetRef ref, RawChallan ch) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(tr(d, 'Delete challan?')),
      content: Text('${tr(d, 'Challan')} ${ch.challanNo ?? '–'}\n\n${tr(d, 'Delete this challan? You can restore it for 7 days.')}'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: () => Navigator.pop(d, true),
          child: Text(tr(d, 'Delete')),
        ),
      ],
    ),
  );
  if (ok == true) {
    try {
      await ref.read(shopRepo).deleteChallan(ch.id);
      refreshShop(ref);
      if (context.mounted) showSnack(context, tr(context, 'Challan deleted'));
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }
}

// ---------------------------------------------------------------------------
/// Admin sends a saved Factory challan into production: picks the cutting master
/// and the Top / Pant patterns, which creates the lot. Pops `true` on success.
class _SendToFactoryDialog extends ConsumerStatefulWidget {
  final RawChallan challan;
  const _SendToFactoryDialog({required this.challan});
  @override
  ConsumerState<_SendToFactoryDialog> createState() => _SendToFactoryDialogState();
}

class _SendToFactoryDialogState extends ConsumerState<_SendToFactoryDialog> {
  String? _masterId; // cutting master (a worker)
  String? _topPattern;
  String? _pantPattern;
  bool _busy = false;
  String? _error;

  Future<void> _send() async {
    final lines = widget.challan.lines;
    String? problem;
    if (_masterId == null) {
      problem = 'Select the cutting master.';
    } else if (lines.any((l) => l.cat != 'bottom') && _topPattern == null) {
      problem = 'Select a Top pattern (tops have quantities).';
    } else if (lines.any((l) => l.cat == 'bottom') && _pantPattern == null) {
      problem = 'Select a Pant pattern (pants have quantities).';
    }
    if (problem != null) {
      setState(() => _error = tr(context, problem!));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(shopRepo).sendToFactory(widget.challan.id,
          masterId: _masterId!, patternTop: _topPattern, patternPant: _pantPattern);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final workers = ref.watch(workersProvider).valueOrNull ?? const [];
    final masters = workers.where((w) => w.isActive && w.types.contains(WorkType.cut)).toList();
    final patterns = ref.watch(patternsProvider).valueOrNull ?? const [];
    return AlertDialog(
      title: Text(tr(context, 'Send to factory')),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${tr(context, 'Challan')} ${widget.challan.challanNo ?? '–'} · ${widget.challan.piecesSent} ${tr(context, 'pcs')}',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const VGap(Gap.md),
            DropdownButtonFormField<String>(
              value: _masterId,
              isExpanded: true,
              decoration: InputDecoration(labelText: tr(context, 'Cutting master'), border: const OutlineInputBorder()),
              items: [for (final w in masters) DropdownMenuItem(value: w.id, child: Text(w.fullName))],
              onChanged: (v) => setState(() => _masterId = v),
            ),
            const VGap(Gap.md),
            DropdownButtonFormField<String?>(
              value: _topPattern,
              isExpanded: true,
              decoration: InputDecoration(labelText: tr(context, 'Top pattern'), border: const OutlineInputBorder()),
              items: [
                DropdownMenuItem<String?>(value: null, child: Text(tr(context, 'None'))),
                for (final p in patterns) DropdownMenuItem<String?>(value: p.id, child: Text(p.name)),
              ],
              onChanged: (v) => setState(() => _topPattern = v),
            ),
            const VGap(Gap.md),
            DropdownButtonFormField<String?>(
              value: _pantPattern,
              isExpanded: true,
              decoration: InputDecoration(labelText: tr(context, 'Pant pattern'), border: const OutlineInputBorder()),
              items: [
                DropdownMenuItem<String?>(value: null, child: Text(tr(context, 'None'))),
                for (final p in patterns) DropdownMenuItem<String?>(value: p.id, child: Text(p.name)),
              ],
              onChanged: (v) => setState(() => _pantPattern = v),
            ),
            if (_error != null) ...[
              const VGap(Gap.sm),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: Text(tr(context, 'Cancel'))),
        FilledButton(onPressed: _busy ? null : _send, child: Text(tr(context, 'Send to factory'))),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
/// Admin edit of a stock challan: header fields + the cloth per colour line
/// (lot, metres to use, metres per piece). Pieces/sizes are recomputed with
/// [cutPlan]; saving replaces the challan's lines (and rebuilds the Factory lot
/// when it hasn't entered production).
class _EditLine {
  String? lotId;
  final String cat;
  final TextEditingController use;
  final TextEditingController per;
  _EditLine(this.lotId, this.cat, String useText, String perText)
      : use = TextEditingController(text: useText),
        per = TextEditingController(text: perText);
}

class EditChallanScreen extends ConsumerStatefulWidget {
  final RawChallan challan;
  const EditChallanScreen({super.key, required this.challan});
  @override
  ConsumerState<EditChallanScreen> createState() => _EditChallanScreenState();
}

class _EditChallanScreenState extends ConsumerState<EditChallanScreen> {
  late final TextEditingController _challanNo;
  late final TextEditingController _design;
  late final TextEditingController _length;
  late final TextEditingController _astar;
  late DateTime _date;
  DateTime? _returnDate;
  String? _jobberId;
  late final List<_EditLine> _lines;
  bool _checking = true; // checking whether the factory lot is already in production
  String? _lockNote; // non-null → cloth can't be edited (header only)
  bool _busy = false;

  RawChallan get ch => widget.challan;

  static String _fmt(num n) {
    final s = n.toStringAsFixed(2);
    return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
  }

  @override
  void initState() {
    super.initState();
    _challanNo = TextEditingController(text: ch.challanNo ?? '');
    _design = TextEditingController(text: ch.designNo ?? '');
    _length = TextEditingController(text: ch.lengthInch ?? '');
    _astar = TextEditingController(text: ch.astar ?? '');
    _date = ch.chDate ?? DateTime.now();
    _returnDate = ch.returnDate;
    _jobberId = ch.jobberId;
    _lines = [
      for (final l in ch.lines)
        _EditLine(l.rawLotId, l.cat, _fmt(l.metresUsed), l.metresPerPiece > 0 ? _fmt(l.metresPerPiece) : ''),
    ];
    _checkLock();
  }

  Future<void> _checkLock() async {
    String? note;
    try {
      if (ch.isFactory && ch.lotId != null) {
        if (await ref.read(shopRepo).lotInProduction(ch.lotId!)) {
          note = "Lot already in production — cloth can't be changed.";
        }
      } else if (!ch.isFactory && ch.recvDate != null) {
        note = "Goods already received — cloth can't be changed.";
      }
    } catch (_) {
      note = "Couldn't verify the lot status — cloth can't be changed.";
    }
    if (!mounted) return;
    setState(() {
      _lockNote = note;
      _checking = false;
    });
  }

  @override
  void dispose() {
    _challanNo.dispose();
    _design.dispose();
    _length.dispose();
    _astar.dispose();
    for (final l in _lines) {
      l.use.dispose();
      l.per.dispose();
    }
    super.dispose();
  }

  /// Per-lot balance with THIS challan's own usage added back.
  Map<String, num> _baseBalance(Map<String, num> bal) {
    final out = Map<String, num>.from(bal);
    for (final l in ch.lines) {
      if (l.rawLotId != null) out[l.rawLotId!] = (out[l.rawLotId!] ?? 0) + l.metresUsed;
    }
    return out;
  }

  /// Plans for every line, sequentially so two lines on one lot can't overdraw it.
  List<({CutPlan plan, num per, num avail, RawLot? lot})> _plans(List<RawLot> lots, Map<String, num> base) {
    final remaining = Map<String, num>.from(base);
    final out = <({CutPlan plan, num per, num avail, RawLot? lot})>[];
    for (final l in _lines) {
      RawLot? lot;
      for (final x in lots) {
        if (x.id == l.lotId) lot = x;
      }
      final per = num.tryParse(l.per.text.trim()) ?? 0;
      final avail = lot == null ? 0 : (remaining[lot.id] ?? 0);
      final useV = num.tryParse(l.use.text.trim());
      final plan = cutPlan(avail, per, useMetres: (useV != null && useV > 0) ? useV : null);
      if (lot != null) remaining[lot.id] = avail - plan.used;
      out.add((plan: plan, per: per, avail: avail, lot: lot));
    }
    return out;
  }

  Future<void> _save(List<({CutPlan plan, num per, num avail, RawLot? lot})> plans) async {
    final editCloth = _lockNote == null;
    if (editCloth) {
      for (final p in plans) {
        if (p.lot == null || p.per <= 0 || p.plan.total < 1) {
          showSnack(context, tr(context, 'Pick a lot with enough cloth for at least one piece.'), error: true);
          return;
        }
      }
    }
    setState(() => _busy = true);
    try {
      final repo = ref.read(shopRepo);
      await repo.updateChallan(ch.id,
          challanNo: _challanNo.text, designNo: _design.text, date: _date, returnDate: _returnDate,
          jobberId: _jobberId, lengthInch: _length.text, astar: _astar.text);
      if (editCloth) {
        await repo.updateChallanLines(ch.id, [
          for (var i = 0; i < plans.length; i++)
            RawLineDraft(
              rawLotId: plans[i].lot!.id,
              colour: plans[i].lot!.colour,
              cat: _lines[i].cat,
              metresUsed: plans[i].plan.used,
              metresPerPiece: plans[i].per,
              sizes: plans[i].plan.sizes,
              pieces: plans[i].plan.total,
              leftM: plans[i].plan.left,
            ),
        ]);
      }
      if (!mounted) return;
      refreshShop(ref);
      Navigator.of(context).pop();
      showSnack(context, tr(context, 'Challan updated'));
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lots = ref.watch(shopLotsProvider).valueOrNull ?? const <RawLot>[];
    final base = _baseBalance(ref.watch(shopBalancesProvider));
    final jobbers = ref.watch(jobbersProvider).valueOrNull ?? const <RawJobber>[];
    final plans = _plans(lots, base);
    final total = plans.fold<int>(0, (a, p) => a + p.plan.total);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Edit challan'))),
      body: ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          _field(_challanNo, tr(context, 'Challan number')),
          _field(_design, tr(context, 'Design number')),
          _dateTile(context, tr(context, 'Date'), _date, (d) => setState(() => _date = d)),
          _dateTile(context, tr(context, 'Return date'), _returnDate, (d) => setState(() => _returnDate = d), optional: true),
          DropdownButtonFormField<String>(
            value: _jobberId,
            isExpanded: true,
            decoration: InputDecoration(
                labelText: ch.isFactory ? tr(context, 'Cutting master') : tr(context, "Jobber's name"), border: const OutlineInputBorder()),
            items: [for (final j in jobbers) DropdownMenuItem(value: j.id, child: Text(j.name))],
            onChanged: (v) => setState(() => _jobberId = v),
          ),
          const VGap(Gap.sm),
          _field(_length, tr(context, 'Length in inches (optional)')),
          _field(_astar, tr(context, 'Astar (optional)')),
          const Divider(height: Gap.xl),
          Text(tr(context, 'Cloth'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const VGap(Gap.sm),
          if (_checking)
            const Padding(padding: EdgeInsets.all(Gap.md), child: Center(child: CircularProgressIndicator()))
          else if (_lockNote != null)
            Text(tr(context, _lockNote!), style: TextStyle(color: muted))
          else ...[
            for (var i = 0; i < _lines.length; i++) _lineCard(context, i, lots, base, plans[i]),
            if (_lines.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: Text('${tr(context, 'Total')}: $total ${tr(context, 'pcs')}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              ),
          ],
          const VGap(Gap.md),
          GradientButton(
            label: tr(context, 'Save'),
            busy: _busy,
            onPressed: (_busy || _checking) ? null : () => _save(plans),
          ),
          const VGap(Gap.xl),
        ],
      ),
    );
  }

  Widget _lineCard(BuildContext context, int i, List<RawLot> lots, Map<String, num> base,
      ({CutPlan plan, num per, num avail, RawLot? lot}) p) {
    final line = _lines[i];
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final options = lots.where((lot) {
      if ((lot.fabric?.cat ?? 'top') != line.cat) return false;
      return (base[lot.id] ?? 0) > 0.001 || lot.id == line.lotId;
    }).toList();
    String label(RawLot lot) =>
        '${lot.colour.isEmpty ? tr(context, 'Colour') : lot.colour} · ${lot.fabric?.name ?? ''} · Bill ${lot.inward?.partyBillNo ?? '–'} · ${metres(base[lot.id] ?? 0)} m';
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(line.cat == 'bottom' ? tr(context, 'Bottom') : tr(context, 'Top'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const VGap(Gap.xs),
          DropdownButtonFormField<String>(
            value: options.any((o) => o.id == line.lotId) ? line.lotId : null,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr(context, 'Lot'), border: const OutlineInputBorder(), isDense: true),
            items: [for (final o in options) DropdownMenuItem(value: o.id, child: Text(label(o), overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() {
              line.lotId = v;
              line.use.text = ''; // new lot → whole lot until set
            }),
          ),
          const VGap(Gap.sm),
          Row(children: [
            Expanded(
              child: TextField(
                controller: line.use,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                    labelText: tr(context, 'Metres to use (optional)'), hintText: tr(context, 'whole lot'), border: const OutlineInputBorder(), isDense: true),
              ),
            ),
            const HGap(Gap.sm),
            Expanded(
              child: TextField(
                controller: line.per,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: tr(context, 'Metres per piece'), border: const OutlineInputBorder(), isDense: true),
              ),
            ),
          ]),
          const VGap(Gap.sm),
          if (p.lot == null)
            Text(tr(context, 'Pick a lot.'), style: const TextStyle(color: AppColors.danger))
          else if (p.per <= 0)
            Text(tr(context, 'Enter the metres per piece.'), style: TextStyle(color: muted))
          else if (p.plan.total < 1)
            Text(tr(context, 'Not enough cloth for one piece.'), style: const TextStyle(color: AppColors.danger))
          else ...[
            Text('M ${p.plan.sizes[0]} · L ${p.plan.sizes[1]} · XL ${p.plan.sizes[2]} · XXL ${p.plan.sizes[3]} = ${p.plan.total} ${tr(context, 'pieces')}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${metres(p.plan.used)} m ${tr(context, 'used')} · ${metres(p.plan.left)} m ${tr(context, 'cloth left')}',
                style: TextStyle(color: muted, fontSize: 13)),
          ],
        ]),
      ),
    );
  }

  Widget _field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: Gap.sm),
        child: TextField(controller: c, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder())),
      );

  Widget _dateTile(BuildContext context, String label, DateTime? value, ValueChanged<DateTime> onPick, {bool optional = false}) => Padding(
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
class ChallanFormScreen extends ConsumerStatefulWidget {
  const ChallanFormScreen({super.key});
  @override
  ConsumerState<ChallanFormScreen> createState() => _ChallanFormScreenState();
}

class _ChallanFormScreenState extends ConsumerState<ChallanFormScreen> {
  String _jobType = 'outside';
  DateTime _date = DateTime.now();
  DateTime? _returnDate = DateTime.now().add(const Duration(days: 21));
  final _design = TextEditingController();
  final _astar = TextEditingController();
  final _length = TextEditingController();
  String? _jobberId;
  String? _handworkId; // optional link to a standalone handwork challan
  // Selected inwards per side. Each one is its own material block (a widget that
  // owns its Cut + "metres to use" controllers); the parent only reads them at
  // submit and never rebuilds on keystrokes.
  final List<String> _topInwardIds = [];
  final List<String> _bottomInwardIds = [];
  final Map<String, GlobalKey<_MaterialBlockState>> _blockKeys = {};
  Uint8List? _challanPhoto; // optional; shown on the card/PDF (Factory: also the lot)
  bool _sampleRequired = false; // Factory: hold the lot in cutting until sample approved
  bool _busy = false;

  @override
  void dispose() {
    _design.dispose();
    _astar.dispose();
    _length.dispose();
    super.dispose();
  }

  /// lots grouped by inward for one category, with remaining balance.
  Map<String, List<RawLot>> _groups(List<RawLot> lots, Map<String, num> bal, String cat, List<String> keepIds) {
    final g = <String, List<RawLot>>{};
    for (final lot in lots) {
      if ((lot.fabric?.cat ?? 'top') != cat) continue;
      final remaining = bal[lot.id] ?? 0;
      if (remaining <= 0.001 && !keepIds.contains(lot.inwardId)) continue;
      g.putIfAbsent(lot.inwardId, () => []).add(lot);
    }
    return g;
  }

  GlobalKey<_MaterialBlockState> _keyFor(String cat, String inwardId) =>
      _blockKeys.putIfAbsent('$cat:$inwardId', () => GlobalKey<_MaterialBlockState>());

  /// Lines from every selected inward on one side, read from the blocks' own controllers.
  List<RawLineDraft> _sideLines(String cat, List<String> ids) {
    final out = <RawLineDraft>[];
    for (final id in ids) {
      final st = _blockKeys['$cat:$id']?.currentState;
      if (st != null) out.addAll(st.buildLines());
    }
    return out;
  }

  /// Cut value of the first selected block on a side (for the challan header).
  num? _firstCut(String cat, List<String> ids) {
    for (final id in ids) {
      final st = _blockKeys['$cat:$id']?.currentState;
      if (st != null) return st.per;
    }
    return null;
  }

  void _addInward(String cat, List<String> ids, String? id) {
    if (id == null || ids.contains(id)) return;
    setState(() => ids.add(id));
  }

  void _removeInward(String cat, List<String> ids, String id) {
    setState(() {
      ids.remove(id);
      _blockKeys.remove('$cat:$id');
    });
  }

  Future<void> _save(List<RawLineDraft> lines, num? topPer, num? bottomPer) async {
    final isFactory = _jobType == 'factory';
    if (!isFactory && _jobberId == null) {
      showSnack(context, tr(context, "Pick the jobber's name first."), error: true);
      return;
    }
    if (lines.isEmpty) {
      showSnack(context, tr(context, 'Pick a lot with enough cloth for at least one piece.'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(shopRepo).createChallan(
            challanNo: '', // auto-assigned from the series
            designNo: _design.text,
            date: _date,
            returnDate: _returnDate,
            jobType: _jobType,
            cuttingType: isFactory ? 'Shop cutting' : null,
            jobberId: isFactory ? null : _jobberId, // outside = jobber; factory has none
            topCut: topPer,
            bottomCut: bottomPer,
            astar: _astar.text,
            lengthInch: _length.text,
            challanPhoto: _challanPhoto,
            sampleRequired: isFactory && _sampleRequired,
            handworkId: isFactory ? null : _handworkId,
            lines: lines,
          );
      if (!mounted) return;
      refreshShop(ref);
      Navigator.of(context).pop();
      showSnack(context, isFactory ? tr(context, 'Factory challan saved — not sent to factory yet') : tr(context, 'Stock challan saved'));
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
    final handwork = ref.watch(handworkProvider).valueOrNull ?? const [];
    final topGroups = _groups(lots, bal, 'top', _topInwardIds);
    final bottomGroups = _groups(lots, bal, 'bottom', _bottomInwardIds);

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
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: Text(tr(context, 'Challan number is assigned automatically.'),
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
          ),
          _text(_design, tr(context, 'Design number')),
          _dateField(context, tr(context, 'Return date'), _returnDate, (d) => setState(() => _returnDate = d), optional: true),
          if (_jobType == 'factory') ...[
            Padding(
              padding: const EdgeInsets.only(top: Gap.xs, bottom: Gap.sm),
              child: Text(tr(context, 'Cutting: Shop cutting'),
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _sampleRequired,
              onChanged: (v) => setState(() => _sampleRequired = v),
              title: Text(tr(context, 'Sample approval required')),
              subtitle: Text(tr(context, 'Hold the lot in cutting until a sample is approved before stitching.'),
                  style: const TextStyle(fontSize: 12)),
            ),
          ],
          const VGap(Gap.xs),
          if (_jobType != 'factory') ...[
            Text(tr(context, "Jobber's name"), style: _lblStyle(context)),
            const VGap(Gap.xs),
            DropdownButtonFormField<String>(
              value: _jobberId,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              hint: Text(tr(context, 'Select name')),
              items: [for (final j in jobbers) DropdownMenuItem(value: j.id, child: Text(j.name))],
              onChanged: (v) => setState(() => _jobberId = v),
            ),
            TextButton.icon(onPressed: _addJobber, icon: const Icon(Icons.add, size: 18), label: Text(tr(context, 'Add name'))),
            const VGap(Gap.sm),
            Text(tr(context, 'Link handwork challan (optional)'), style: _lblStyle(context)),
            const VGap(Gap.xs),
            DropdownButtonFormField<String?>(
              value: _handworkId,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              hint: Text(tr(context, 'None')),
              items: [
                DropdownMenuItem<String?>(value: null, child: Text(tr(context, 'None'))),
                for (final h in handwork)
                  DropdownMenuItem<String?>(
                    value: h.id,
                    child: Text(
                      [
                        if (h.designNo.isNotEmpty) '${tr(context, 'Design')} ${h.designNo}',
                        if (h.party.isNotEmpty) h.party,
                        h.isClosed ? tr(context, 'Closed') : tr(context, 'Open'),
                      ].join(' · '),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _handworkId = v),
            ),
          ],
          const VGap(Gap.sm),
          PhotoField(label: tr(context, 'Challan photo (optional)'), required: false, onChanged: (b) => _challanPhoto = b),
          const VGap(Gap.sm),
          _text(_length, tr(context, 'Length in inches (optional)')),
          _text(_astar, tr(context, 'Astar (optional)')),
          const Divider(height: Gap.xl),
          Text(tr(context, 'Pick the cloth to hand out. Add Top, Bottom, or both.'),
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
          const VGap(Gap.md),
          _materialSide(
            context: context,
            cat: 'top',
            title: tr(context, 'Top material'),
            addLabel: tr(context, 'Add top material'),
            perLabel: tr(context, 'Top cut (metres per piece)'),
            defaultPer: '1.40',
            ids: _topInwardIds,
            groups: topGroups,
            bal: bal,
          ),
          const VGap(Gap.md),
          _materialSide(
            context: context,
            cat: 'bottom',
            title: tr(context, 'Bottom material'),
            addLabel: tr(context, 'Add bottom material'),
            perLabel: tr(context, 'Bottom cut (metres per piece)'),
            defaultPer: '1.45',
            ids: _bottomInwardIds,
            groups: bottomGroups,
            bal: bal,
          ),
          const VGap(Gap.md),
          GradientButton(
            label: tr(context, 'Save stock challan'),
            busy: _busy,
            onPressed: _busy ? null : _submit,
          ),
          const VGap(Gap.xl),
        ],
      ),
    );
  }

  /// Reads the blocks' controllers (no rebuild needed) and saves.
  void _submit() {
    final lines = [
      ..._sideLines('top', _topInwardIds),
      ..._sideLines('bottom', _bottomInwardIds),
    ];
    _save(lines, _firstCut('top', _topInwardIds), _firstCut('bottom', _bottomInwardIds));
  }

  Widget _materialSide({
    required BuildContext context,
    required String cat,
    required String title,
    required String addLabel,
    required String perLabel,
    required String defaultPer,
    required List<String> ids,
    required Map<String, List<RawLot>> groups,
    required Map<String, num> bal,
  }) {
    final available = groups.entries.where((e) => !ids.contains(e.key)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: _lblStyle(context)),
      const VGap(Gap.xs),
      for (final id in ids)
        if (groups[id] != null)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: _MaterialBlock(
              key: _keyFor(cat, id),
              cat: cat,
              label: _groupLabel(groups[id]!, bal),
              perLabel: perLabel,
              defaultPer: defaultPer,
              group: groups[id]!,
              bal: bal,
              onRemove: () => _removeInward(cat, ids, id),
            ),
          ),
      if (available.isNotEmpty)
        DropdownButtonFormField<String>(
          // Re-keyed on the selection count so the control resets to the hint after each pick.
          key: ValueKey('add-$cat-${ids.length}'),
          value: null,
          isExpanded: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
          hint: Text('+ $addLabel'),
          items: [
            for (final e in available)
              DropdownMenuItem(value: e.key, child: Text(_groupLabel(e.value, bal), overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => _addInward(cat, ids, v),
        ),
    ]);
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
/// One selected stock inward on the new-challan form. Owns its Cut controller and
/// the per-lot "Metres to use" controllers and rebuilds ONLY itself while typing,
/// so the parent form never rebuilds (and fields keep focus).
class _MaterialBlock extends StatefulWidget {
  final String cat;
  final String label;
  final String perLabel;
  final String defaultPer;
  final List<RawLot> group;
  final Map<String, num> bal;
  final VoidCallback onRemove;
  const _MaterialBlock({
    super.key,
    required this.cat,
    required this.label,
    required this.perLabel,
    required this.defaultPer,
    required this.group,
    required this.bal,
    required this.onRemove,
  });
  @override
  State<_MaterialBlock> createState() => _MaterialBlockState();
}

class _MaterialBlockState extends State<_MaterialBlock> {
  late final TextEditingController _perCtrl = TextEditingController(text: widget.defaultPer);
  final Map<String, TextEditingController> _useM = {};

  @override
  void dispose() {
    _perCtrl.dispose();
    for (final c in _useM.values) {
      c.dispose();
    }
    super.dispose();
  }

  num get per => num.tryParse(_perCtrl.text.trim()) ?? 0;

  TextEditingController _useCtrl(String lotId) => _useM.putIfAbsent(lotId, () => TextEditingController());
  num? _useMetresFor(String lotId) {
    final v = num.tryParse(_useM[lotId]?.text.trim() ?? '');
    return (v != null && v > 0) ? v : null;
  }

  /// Read by the parent at submit time.
  List<RawLineDraft> buildLines() {
    final out = <RawLineDraft>[];
    final p0 = per;
    if (p0 <= 0) return out;
    for (final lot in widget.group) {
      final p = cutPlan(widget.bal[lot.id] ?? 0, p0, useMetres: _useMetresFor(lot.id));
      if (p.total < 1) continue;
      out.add(RawLineDraft(
        rawLotId: lot.id,
        colour: lot.colour,
        cat: widget.cat,
        metresUsed: p.used,
        metresPerPiece: p0,
        sizes: p.sizes,
        pieces: p.total,
        leftM: p.left,
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Container(
      padding: const EdgeInsets.all(Gap.sm),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w700))),
          IconButton(
            tooltip: tr(context, 'Remove'),
            icon: const Icon(Icons.close),
            onPressed: widget.onRemove,
          ),
        ]),
        const VGap(Gap.sm),
        TextField(
          key: ValueKey('per-${widget.cat}-${widget.group.first.inwardId}'),
          controller: _perCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}), // local rebuild only
          decoration: InputDecoration(labelText: widget.perLabel, border: const OutlineInputBorder()),
        ),
        const VGap(Gap.sm),
        for (final lot in widget.group) _planRow(context, lot, widget.bal[lot.id] ?? 0, muted),
      ]),
    );
  }

  Widget _planRow(BuildContext context, RawLot lot, num balance, TextStyle muted) {
    final per = this.per;
    final p = cutPlan(balance, per, useMetres: _useMetresFor(lot.id));
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(lot.colour.isEmpty ? tr(context, 'Colour') : lot.colour, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${metres(balance)} m ${tr(context, 'left')}', style: muted),
          ]),
          const VGap(Gap.sm),
          TextField(
            key: ValueKey('use-${lot.id}'),
            controller: _useCtrl(lot.id),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}), // local rebuild only
            decoration: InputDecoration(
              labelText: tr(context, 'Metres to use (optional)'),
              hintText: tr(context, 'whole lot'),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const VGap(Gap.sm),
          if (per <= 0)
            Text(tr(context, 'Enter the metres per piece.'), style: muted)
          else if (p.total < 1)
            Text(tr(context, 'Not enough cloth for one piece.'), style: const TextStyle(color: AppColors.danger))
          else ...[
            Text('M ${p.sizes[0]} · L ${p.sizes[1]} · XL ${p.sizes[2]} · XXL ${p.sizes[3]} = ${p.total} ${tr(context, 'pieces')}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${metres(p.used)} m ${tr(context, 'used')} · ${metres(p.left)} m ${tr(context, 'cloth left')}',
                style: muted.copyWith(fontSize: 13)),
          ],
        ]),
      ),
    );
  }
}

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
      // Full quantity back → challan closes; a partial receipt keeps it Open.
      final sent = widget.challan.piecesSent;
      final got = _recv.values.fold<int>(0, (a, s) => a + s.fold(0, (x, y) => x + y));
      showSnack(context, (sent > 0 && got >= sent)
          ? tr(context, 'Goods received. Challan closed')
          : tr(context, 'Partial goods received. Challan stays Open'));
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
