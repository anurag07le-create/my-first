import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../data/shop_repo.dart';
import '../../models/shop.dart';
import '../../providers/providers.dart';
import '../common/photo_field.dart';
import '../common/supa_image.dart';
import '../common/widgets.dart';
import 'cut_plan.dart';
import 'shop_search_screen.dart';

class ShopInwardScreen extends ConsumerWidget {
  const ShopInwardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lotsA = ref.watch(shopLotsProvider);
    final readOnly = ref.watch(profileProvider).valueOrNull?.readOnly ?? false;
    final canDelete = ref.watch(profileProvider).valueOrNull?.canDeleteShop ?? false;
    final deleted = canDelete ? ref.watch(shopDeletedInwardsProvider).valueOrNull : null;
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Stock inward')), actions: [shopSearchButton(context)]),
      floatingActionButton: readOnly
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const InwardFormScreen())),
              icon: const Icon(Icons.add),
              label: Text(tr(context, 'New inward')),
            ),
      body: lotsA.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: '$e', onRetry: () => refreshShop(ref)),
        data: (lots) {
          // group lots by inward
          final byInward = <String, List<RawLot>>{};
          final inwards = <String, RawInward>{};
          for (final lot in lots) {
            byInward.putIfAbsent(lot.inwardId, () => []).add(lot);
            if (lot.inward != null) inwards[lot.inwardId] = lot.inward!;
          }
          final empty = EmptyState(icon: Icons.call_received, title: tr(context, 'No stock inward yet.'), subtitle: tr(context, 'Tap New inward to record cloth received from a party.'));
          // those who can restore still need the section below when nothing is live
          if (byInward.isEmpty && !canDelete) return empty;
          final ids = inwards.keys.toList()
            ..sort((a, b) => (inwards[b]!.inwDate ?? DateTime(2000)).compareTo(inwards[a]!.inwDate ?? DateTime(2000)));
          return ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              if (byInward.isEmpty) empty,
              for (final id in ids) _inwardCard(context, ref, inwards[id]!, byInward[id]!),
              if (deleted != null)
                RecentlyDeletedSection(items: [
                  for (final d in deleted)
                    (
                      title: '${d.inward.fabric?.name ?? tr(context, 'Fabric')} · ${metres(d.lots.fold<num>(0, (a, l) => a + l.metres))} m',
                      subtitle: '${dateOnly(d.inward.inwDate)} · ${d.inward.party?.isNotEmpty == true ? d.inward.party : tr(context, 'No party')} · ${tr(context, 'Bill')} ${d.inward.partyBillNo ?? '–'}',
                      onRestore: () => _restoreInward(context, ref, d.inward.id),
                    ),
                ]),
              const VGap(80),
            ],
          );
        },
      ),
    );
  }

  Widget _inwardCard(BuildContext context, WidgetRef ref, RawInward inw, List<RawLot> lots) {
    final total = lots.fold<num>(0, (a, l) => a + l.metres);
    final f = inw.fabric;
    final hasPhoto = inw.photoUrl != null && inw.photoUrl!.isNotEmpty;
    final isAdmin = ref.watch(profileProvider).valueOrNull?.isAdmin ?? false;
    final canDelete = ref.watch(profileProvider).valueOrNull?.canDeleteShop ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(
                child: Text('${f?.name ?? tr(context, 'Fabric')} · ${f?.catLabel ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text('${metres(total)} m', style: const TextStyle(fontWeight: FontWeight.w800)),
                if (isAdmin)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    tooltip: tr(context, 'Edit'),
                    onPressed: () => _editInward(context, ref, inw),
                  ),
                if (canDelete)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_outline, color: AppColors.danger, size: 20),
                    tooltip: tr(context, 'Delete'),
                    onPressed: () => _confirmDeleteInward(context, ref, inw),
                  ),
              ]),
            ]),
            const VGap(2),
            Text(
              '${dateOnly(inw.inwDate)} · ${inw.party?.isNotEmpty == true ? inw.party : tr(context, 'No party')} · ${tr(context, 'Bill')} ${inw.partyBillNo ?? '–'}',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
            ),
            const VGap(Gap.sm),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final l in lots)
                StatusPill('${l.colour.isEmpty ? tr(context, 'Colour') : l.colour} · ${metres(l.metres)} m',
                    fg: Theme.of(context).colorScheme.onSurfaceVariant, bg: Theme.of(context).colorScheme.surfaceContainerHighest),
            ]),
            const VGap(Gap.sm),
            Row(children: [
              if (hasPhoto) ...[
                SupaImage(bucket: 'raw-photos', path: inw.photoUrl!, width: 54, height: 54, radius: 8),
                const HGap(Gap.sm),
              ],
              TextButton.icon(
                onPressed: () => _changePhoto(context, ref, inw.id),
                icon: Icon(hasPhoto ? Icons.edit_outlined : Icons.add_a_photo_outlined, size: 18),
                label: Text(hasPhoto ? tr(context, 'Change photo') : tr(context, 'Add photo')),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Future<void> _editInward(BuildContext context, WidgetRef ref, RawInward inw) async {
    final party = TextEditingController(text: inw.party ?? '');
    final challan = TextEditingController(text: inw.partyChallanNo ?? '');
    final bill = TextEditingController(text: inw.partyBillNo ?? '');
    DateTime date = inw.inwDate ?? DateTime.now();
    DateTime? billDate = inw.billDate;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => AlertDialog(
          title: Text(tr(d, 'Edit stock inward')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: party, decoration: InputDecoration(labelText: tr(d, 'Party name'))),
              TextField(controller: challan, decoration: InputDecoration(labelText: tr(d, 'Party challan number'))),
              TextField(controller: bill, decoration: InputDecoration(labelText: tr(d, 'Party bill number'))),
              const VGap(Gap.sm),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr(d, 'Date')),
                subtitle: Text(dateOnly(date)),
                trailing: const Icon(Icons.calendar_today, size: 18),
                onTap: () async {
                  final x = await showDatePicker(context: d, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2100));
                  if (x != null) setS(() => date = x);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr(d, 'Bill date')),
                subtitle: Text(billDate == null ? tr(d, 'Optional') : dateOnly(billDate)),
                trailing: const Icon(Icons.calendar_today, size: 18),
                onTap: () async {
                  final x = await showDatePicker(context: d, initialDate: billDate ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));
                  if (x != null) setS(() => billDate = x);
                },
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr(d, 'Save'))),
          ],
        ),
      ),
    );
    if (ok == true) {
      try {
        await ref.read(shopRepo).updateInward(inw.id,
            date: date, party: party.text, partyChallan: challan.text, partyBill: bill.text, billDate: billDate);
        refreshShop(ref);
        if (context.mounted) showSnack(context, tr(context, 'Stock inward updated'));
      } catch (e) {
        if (context.mounted) showSnack(context, '$e', error: true);
      }
    }
    party.dispose();
    challan.dispose();
    bill.dispose();
  }

  Future<void> _confirmDeleteInward(BuildContext context, WidgetRef ref, RawInward inw) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr(d, 'Delete stock inward?')),
        content: Text(
            '${inw.fabric?.name ?? tr(d, 'Fabric')} · ${inw.party?.isNotEmpty == true ? inw.party : tr(d, 'No party')}\n\n${tr(d, 'Delete this stock inward? You can restore it for 7 days.')}'),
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
    if (ok != true) return;
    try {
      await ref.read(shopRepo).deleteInward(inw.id);
      refreshShop(ref);
      if (context.mounted) showSnack(context, tr(context, 'Stock inward deleted'));
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _restoreInward(BuildContext context, WidgetRef ref, String inwardId) async {
    try {
      await ref.read(shopRepo).restoreInward(inwardId);
      refreshShop(ref);
      if (context.mounted) showSnack(context, tr(context, 'Restored'));
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _changePhoto(BuildContext context, WidgetRef ref, String inwardId) async {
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
    try {
      await ref.read(shopRepo).setInwardPhoto(inwardId, bytes);
      refreshShop(ref);
      if (context.mounted) showSnack(context, tr(context, 'Photo updated'));
    } catch (e) {
      if (context.mounted) showSnack(context, '$e', error: true);
    }
  }
}

// ---------------------------------------------------------------------------
class InwardFormScreen extends ConsumerStatefulWidget {
  const InwardFormScreen({super.key});
  @override
  ConsumerState<InwardFormScreen> createState() => _InwardFormScreenState();
}

class _ColourRow {
  final TextEditingController colour = TextEditingController();
  final TextEditingController rolls = TextEditingController();
}

/// One fabric within the receipt (a receipt can hold Top AND Bottom together).
class _FabricBlock {
  String cat; // top | bottom
  String? fabricId;
  final List<_ColourRow> cols;
  _FabricBlock({this.cat = 'top', this.fabricId}) : cols = [_ColourRow(), _ColourRow()];
}

class _InwardFormScreenState extends ConsumerState<InwardFormScreen> {
  DateTime _date = DateTime.now();
  DateTime? _billDate;
  final _party = TextEditingController();
  final _challan = TextEditingController();
  final _bill = TextEditingController();
  Uint8List? _photo;
  final List<_FabricBlock> _blocks = [_FabricBlock(cat: 'top')];
  bool _busy = false;

  @override
  void dispose() {
    _party.dispose();
    _challan.dispose();
    _bill.dispose();
    for (final b in _blocks) {
      for (final c in b.cols) {
        c.colour.dispose();
        c.rolls.dispose();
      }
    }
    super.dispose();
  }

  num get _total {
    num g = 0;
    for (final b in _blocks) {
      for (final c in b.cols) {
        g += parseRolls(c.rolls.text).fold<num>(0, (a, b) => a + b);
      }
    }
    return g;
  }

  Future<void> _save() async {
    final blocks = <InwardBlock>[];
    for (final b in _blocks) {
      final colours = <({String colour, List<num> rolls})>[];
      for (final c in b.cols) {
        final r = parseRolls(c.rolls.text);
        if (r.isNotEmpty) colours.add((colour: c.colour.text.trim(), rolls: r));
      }
      if (colours.isEmpty) continue; // nothing entered for this fabric
      if (b.fabricId == null) {
        showSnack(context, tr(context, 'Pick a fabric for each material.'), error: true);
        return;
      }
      blocks.add(InwardBlock(fabricTypeId: b.fabricId!, colours: colours));
    }
    if (blocks.isEmpty) {
      showSnack(context, tr(context, 'Pick a fabric and enter the lumps for at least one colour.'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(shopRepo).createInward(
            date: _date,
            party: _party.text,
            partyChallan: _challan.text,
            partyBill: _bill.text,
            billDate: _billDate,
            photo: _photo,
            blocks: blocks,
          );
      if (!mounted) return;
      refreshShop(ref);
      Navigator.of(context).pop();
      showSnack(context, tr(context, 'Stock inward saved'));
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'New inward'))),
      body: ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          _dateField(context, tr(context, 'Date'), _date, (d) => setState(() => _date = d)),
          _text(_party, tr(context, 'Party name')),
          _text(_challan, tr(context, 'Party challan number')),
          _text(_bill, tr(context, 'Party bill number')),
          _dateField(context, tr(context, 'Bill date'), _billDate, (d) => setState(() => _billDate = d), optional: true),
          const VGap(Gap.md),
          PhotoField(label: tr(context, 'Picture (optional)'), required: false, onChanged: (b) => _photo = b),
          const Divider(height: Gap.xl),
          for (var i = 0; i < _blocks.length; i++) _blockCard(context, i),
          OutlinedButton.icon(
            onPressed: () => setState(() => _blocks.add(_FabricBlock(cat: 'bottom'))),
            icon: const Icon(Icons.add, size: 18),
            label: Text(tr(context, 'Add another fabric (Top / Bottom)')),
          ),
          const VGap(Gap.md),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(tr(context, 'Total received'), style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${metres(_total)} m', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          ]),
          const VGap(Gap.lg),
          GradientButton(label: tr(context, 'Save inward'), busy: _busy, onPressed: _busy ? null : _save),
          const VGap(Gap.xl),
        ],
      ),
    );
  }

  Widget _blockCard(BuildContext context, int bi) {
    final b = _blocks[bi];
    final fabrics = (ref.watch(fabricTypesProvider).valueOrNull ?? const []).where((f) => f.cat == b.cat).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.lg),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('${tr(context, 'Material')} ${bi + 1}', style: const TextStyle(fontWeight: FontWeight.w800)),
            if (_blocks.length > 1)
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                tooltip: tr(context, 'Remove'),
                onPressed: () => setState(() {
                  for (final c in b.cols) {
                    c.colour.dispose();
                    c.rolls.dispose();
                  }
                  _blocks.removeAt(bi);
                }),
              ),
          ]),
          const VGap(Gap.xs),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'top', label: Text(tr(context, 'Top'))),
              ButtonSegment(value: 'bottom', label: Text(tr(context, 'Bottom'))),
            ],
            selected: {b.cat},
            onSelectionChanged: (s) => setState(() {
              b.cat = s.first;
              b.fabricId = null;
            }),
          ),
          const VGap(Gap.md),
          Text(tr(context, 'Fabric (material type)'), style: _lblStyle(context)),
          const VGap(Gap.xs),
          DropdownButtonFormField<String>(
            value: b.fabricId,
            isExpanded: true,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            hint: Text(tr(context, 'Select fabric')),
            items: [for (final f in fabrics) DropdownMenuItem(value: f.id, child: Text(f.name))],
            onChanged: (v) => setState(() => b.fabricId = v),
          ),
          TextButton.icon(
            onPressed: () => _addFabric(b),
            icon: const Icon(Icons.add, size: 18),
            label: Text('${tr(context, 'Add new fabric under')} ${b.cat == 'top' ? tr(context, 'Top') : tr(context, 'Bottom')}'),
          ),
          const VGap(Gap.sm),
          SectionTitle(tr(context, 'Colours & lumps')),
          for (final c in b.cols) _colourCard(context, c),
          TextButton.icon(onPressed: () => setState(() => b.cols.add(_ColourRow())), icon: const Icon(Icons.add, size: 18), label: Text(tr(context, 'Add colour'))),
        ]),
      ),
    );
  }

  Widget _colourCard(BuildContext context, _ColourRow c) {
    final rolls = parseRolls(c.rolls.text);
    final sum = rolls.fold<num>(0, (a, b) => a + b);
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: c.colour, decoration: InputDecoration(labelText: tr(context, 'Colour'), hintText: 'e.g. Yellow', border: const OutlineInputBorder())),
          const VGap(Gap.sm),
          TextField(
            controller: c.rolls,
            onChanged: (_) => setState(() {}),
            keyboardType: TextInputType.text,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(labelText: tr(context, 'Lumps in metres (space or comma between)'), hintText: '85 86 44.25 73.5', border: const OutlineInputBorder()),
          ),
          const VGap(Gap.xs),
          Text('${rolls.length} ${tr(context, 'lumps')} · ${metres(sum)} m', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
        ]),
      ),
    );
  }

  Future<void> _addFabric(_FabricBlock b) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: Text('${tr(dctx, 'New fabric')} (${b.cat == 'top' ? tr(dctx, 'Top') : tr(dctx, 'Bottom')})'),
        content: TextField(controller: ctrl, autofocus: true, decoration: InputDecoration(hintText: tr(dctx, 'Fabric name'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx, false), child: Text(tr(dctx, 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dctx, true), child: Text(tr(dctx, 'Add'))),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await ref.read(shopRepo).addFabricType(ctrl.text.trim(), b.cat);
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
