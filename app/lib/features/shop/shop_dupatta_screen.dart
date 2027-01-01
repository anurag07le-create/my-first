import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/tokens.dart';
import '../../models/dupatta.dart';
import '../../models/shop.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';

String _dmy(DateTime? d) => d == null
    ? ''
    : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Dupatta section (under the Shop). Three tabs:
///  - Stock  : raw dupatta inward + inventory.
///  - Dying  : send dupatta pieces to a dyer, receive them back dyed.
///  - Attach : attach dyed dupattas to a top/bottom shop challan (within the
///             45-day / 15-day eligibility windows), drawing down the dyed pool.
class ShopDupattaScreen extends ConsumerWidget {
  const ShopDupattaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stock = ref.watch(dupattaStockProvider).valueOrNull ?? const [];
    final dying = ref.watch(dupattaDyingProvider).valueOrNull ?? const [];
    final attach = ref.watch(dupattaAttachProvider).valueOrNull ?? const [];

    final rawIn = stock.fold<int>(0, (a, b) => a + b.pieces);
    final sentToDye = dying.fold<int>(0, (a, b) => a + b.piecesSent);
    final dyedBack = dying.fold<int>(0, (a, b) => a + (b.piecesReceived ?? 0));
    final attached = attach.fold<int>(0, (a, b) => a + b.pieces);
    final rawAvail = rawIn - sentToDye;
    final dyedAvail = dyedBack - attached;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr(context, 'Dupatta')),
          bottom: TabBar(tabs: [
            Tab(text: tr(context, 'Stock')),
            Tab(text: tr(context, 'Dying')),
            Tab(text: tr(context, 'Attach')),
          ]),
        ),
        body: Column(
          children: [
            _balances(context, rawAvail, sentToDye - (dyedBack), dyedAvail),
            Expanded(
              child: TabBarView(children: [
                _StockTab(stock: stock),
                _DyingTab(dying: dying),
                _AttachTab(attach: attach, dyedAvail: dyedAvail),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _balances(BuildContext context, int rawAvail, int inDying, int dyedAvail) {
    Widget chip(String label, int v, Color c) => Expanded(
          child: Column(children: [
            Text('$v', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: c)),
            Text(tr(context, label), style: const TextStyle(fontSize: 11)),
          ]),
        );
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(Gap.md),
      child: AppCard(
        child: Row(children: [
          chip('Raw available', rawAvail, scheme.primary),
          chip('In dying', inDying < 0 ? 0 : inDying, AppColors.warning),
          chip('Dyed available', dyedAvail, AppColors.success),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------- Stock tab
class _StockTab extends ConsumerWidget {
  final List<DupattaStock> stock;
  const _StockTab({required this.stock});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Stack(children: [
      stock.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Gap.xl),
                child: Text(tr(context, 'No dupatta stock yet. Tap “Add stock”.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, 80),
              children: [for (final s in stock) _row(context, ref, s)],
            ),
      Positioned(
        right: Gap.lg,
        bottom: Gap.lg,
        child: FloatingActionButton.extended(
          heroTag: 'dup-stock',
          onPressed: () => _addStock(context, ref),
          icon: const Icon(Icons.add),
          label: Text(tr(context, 'Add stock')),
        ),
      ),
    ]);
  }

  Widget _row(BuildContext context, WidgetRef ref, DupattaStock s) {
    final title = [
      if (s.designNo.isNotEmpty) '${tr(context, 'Design')} ${s.designNo}',
      if (s.colour.isNotEmpty) s.colour,
    ].join('  ·  ');
    return Padding(
      padding: const EdgeInsets.only(top: Gap.sm),
      child: AppCard(
        child: Row(children: [
          Expanded(child: Text(title.isEmpty ? tr(context, 'Dupatta') : title)),
          Text('${s.pieces} ${tr(context, 'pcs')}', style: const TextStyle(fontWeight: FontWeight.w800)),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
            onPressed: () async {
              if (await _confirm(context, '${s.pieces} ${tr(context, 'pcs')}')) {
                await ref.read(dupattaRepo).deleteStock(s.id);
              }
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _addStock(BuildContext context, WidgetRef ref) async {
    final r = await _pieceDialog(context, title: 'Add dupatta stock', askParty: false);
    if (r == null) return;
    try {
      await ref.read(dupattaRepo).addStock(
          designNo: r.designNo, colour: r.colour, pieces: r.pieces, note: r.note);
      if (context.mounted) showSnack(context, tr(context, 'Dupatta stock added'));
    } catch (e) {
      if (context.mounted) showSnack(context, '${tr(context, 'Could not save')}: $e', error: true);
    }
  }
}

// ------------------------------------------------------------------- Dying tab
class _DyingTab extends ConsumerWidget {
  final List<DupattaDying> dying;
  const _DyingTab({required this.dying});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Stack(children: [
      dying.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Gap.xl),
                child: Text(tr(context, 'No dying challans yet. Tap “Send for dying”.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, 80),
              children: [for (final d in dying) _row(context, ref, d)],
            ),
      Positioned(
        right: Gap.lg,
        bottom: Gap.lg,
        child: FloatingActionButton.extended(
          heroTag: 'dup-dye',
          onPressed: () => _send(context, ref),
          icon: const Icon(Icons.send_outlined),
          label: Text(tr(context, 'Send for dying')),
        ),
      ),
    ]);
  }

  Widget _row(BuildContext context, WidgetRef ref, DupattaDying d) {
    final scheme = Theme.of(context).colorScheme;
    final title = [
      d.dyer,
      if (d.designNo.isNotEmpty) '${tr(context, 'Design')} ${d.designNo}',
      if (d.colour.isNotEmpty) d.colour,
    ].where((s) => s.isNotEmpty).join('  ·  ');
    return Padding(
      padding: const EdgeInsets.only(top: Gap.sm),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
              decoration: BoxDecoration(
                color: (d.isReceived ? AppColors.success : AppColors.warning).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(d.isReceived ? tr(context, 'Dyed') : tr(context, 'At dyer'),
                  style: TextStyle(
                      color: d.isReceived ? AppColors.success : AppColors.warning,
                      fontWeight: FontWeight.w700,
                      fontSize: 11)),
            ),
          ]),
          const VGap(4),
          Text(
            d.isReceived
                ? '${tr(context, 'Sent')} ${d.piecesSent} → ${tr(context, 'dyed')} ${d.piecesReceived ?? 0} · ${_dmy(d.dateOut)}'
                : '${tr(context, 'Sent')} ${d.piecesSent} · ${_dmy(d.dateOut)}',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
          const VGap(Gap.sm),
          Row(children: [
            if (!d.isReceived)
              FilledButton.icon(
                onPressed: () => _receive(context, ref, d),
                icon: const Icon(Icons.inventory_2_outlined, size: 18),
                label: Text(tr(context, 'Receive dyed')),
              ),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
              onPressed: () async {
                if (await _confirm(context, tr(context, 'Delete this dying challan?'))) {
                  await ref.read(dupattaRepo).deleteDying(d.id);
                }
              },
            ),
          ]),
        ]),
      ),
    );
  }

  Future<void> _send(BuildContext context, WidgetRef ref) async {
    final r = await _pieceDialog(context, title: 'Send dupatta for dying', askParty: true);
    if (r == null) return;
    try {
      await ref.read(dupattaRepo).createDying(
          dyer: r.party, designNo: r.designNo, colour: r.colour, piecesSent: r.pieces, note: r.note);
      if (context.mounted) showSnack(context, tr(context, 'Sent for dying'));
    } catch (e) {
      if (context.mounted) showSnack(context, '${tr(context, 'Could not save')}: $e', error: true);
    }
  }

  Future<void> _receive(BuildContext context, WidgetRef ref, DupattaDying d) async {
    final got = await _numberDialog(context,
        title: tr(context, 'Receive dyed'), label: tr(context, 'Pieces dyed'), initial: d.piecesSent);
    if (got == null) return;
    try {
      await ref.read(dupattaRepo).receiveDying(d.id, got);
      if (context.mounted) showSnack(context, tr(context, 'Received dyed'));
    } catch (e) {
      if (context.mounted) showSnack(context, '${tr(context, 'Could not save')}: $e', error: true);
    }
  }
}

// ------------------------------------------------------------------ Attach tab
class _AttachTab extends ConsumerWidget {
  final List<DupattaAttach> attach;
  final int dyedAvail;
  const _AttachTab({required this.attach, required this.dyedAvail});

  /// A shop challan is eligible for dupatta attachment while a factory lot is in
  /// production or recently done (~45 days), or an outside/pending challan is at
  /// least 15 days old.
  bool _eligible(RawChallan c) {
    final days = c.chDate == null ? 0 : DateTime.now().difference(c.chDate!).inDays;
    if (c.lotId != null) return !c.closed || days <= 45;
    return days >= 15;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challans = ref.watch(shopChallansProvider).valueOrNull ?? const [];
    final eligible = challans.where(_eligible).toList();
    final byChallan = <String, int>{};
    for (final a in attach) {
      if (a.challanId != null) byChallan[a.challanId!] = (byChallan[a.challanId!] ?? 0) + a.pieces;
    }
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.sm),
          child: Text(tr(context, 'Attach dyed dupattas to a lot / challan:'),
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
        ),
        if (eligible.isEmpty)
          Padding(
            padding: const EdgeInsets.all(Gap.lg),
            child: Text(tr(context, 'No eligible lots or challans right now.'),
                textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
          ),
        for (final c in eligible)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(
                      '${tr(context, 'Ch')}. ${c.challanNo ?? '-'} · ${tr(context, 'Design')} ${c.designNo?.isNotEmpty == true ? c.designNo : '-'}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if ((byChallan[c.id] ?? 0) > 0)
                    Text('${byChallan[c.id]} ${tr(context, 'pcs')}',
                        style: const TextStyle(
                            color: AppColors.success, fontWeight: FontWeight.w700)),
                ]),
                const VGap(2),
                Text(
                    c.lotId != null
                        ? (c.closed ? tr(context, 'Factory lot · completed') : tr(context, 'Factory lot · in production'))
                        : tr(context, 'Outside / pending'),
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
                const VGap(Gap.sm),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => _attach(context, ref, c),
                    icon: const Icon(Icons.add_link, size: 18),
                    label: Text(tr(context, 'Attach dupatta')),
                  ),
                ),
              ]),
            ),
          ),
      ],
    );
  }

  Future<void> _attach(BuildContext context, WidgetRef ref, RawChallan c) async {
    if (dyedAvail <= 0) {
      showSnack(context, tr(context, 'No dyed dupattas available. Receive some from dying first.'),
          error: true);
      return;
    }
    final n = await _numberDialog(context,
        title: '${tr(context, 'Attach dupatta')} · ${tr(context, 'Design')} ${c.designNo ?? ''}',
        label: '${tr(context, 'Pieces')} (${tr(context, 'available')} $dyedAvail)',
        initial: 0);
    if (n == null || n <= 0) return;
    if (n > dyedAvail) {
      if (context.mounted) {
        showSnack(context, '${tr(context, 'Only')} $dyedAvail ${tr(context, 'dyed dupattas available')}', error: true);
      }
      return;
    }
    try {
      await ref.read(dupattaRepo).createAttach(
          challanId: c.id, lotId: c.lotId, designNo: c.designNo ?? '', pieces: n);
      if (context.mounted) showSnack(context, tr(context, 'Dupatta attached'));
    } catch (e) {
      if (context.mounted) showSnack(context, '${tr(context, 'Could not save')}: $e', error: true);
    }
  }
}

// ---------------------------------------------------------------- shared bits
Future<bool> _confirm(BuildContext context, String message) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(tr(d, 'Delete?')),
      content: Text(message),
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
  return ok == true;
}

class _PieceDraft {
  final String party;
  final String designNo;
  final String colour;
  final int pieces;
  final String? note;
  _PieceDraft(this.party, this.designNo, this.colour, this.pieces, this.note);
}

Future<_PieceDraft?> _pieceDialog(BuildContext context,
    {required String title, required bool askParty}) async {
  final party = TextEditingController();
  final design = TextEditingController();
  final colour = TextEditingController();
  final pcs = TextEditingController();
  final note = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(tr(d, title)),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (askParty)
            TextField(
                controller: party,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr(d, 'Dyer name'))),
          if (askParty) const VGap(Gap.sm),
          TextField(
              controller: design,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: tr(d, 'Design number (optional)'))),
          const VGap(Gap.sm),
          TextField(
              controller: colour,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: tr(d, 'Colour (optional)'))),
          const VGap(Gap.sm),
          TextField(
            controller: pcs,
            autofocus: !askParty,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: tr(d, 'Pieces')),
          ),
          const VGap(Gap.sm),
          TextField(controller: note, decoration: InputDecoration(labelText: tr(d, 'Note (optional)'))),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr(d, 'Save'))),
      ],
    ),
  );
  if (ok != true) return null;
  final n = int.tryParse(pcs.text.trim()) ?? 0;
  if (n <= 0) {
    if (context.mounted) showSnack(context, tr(context, 'Enter the number of pieces.'), error: true);
    return null;
  }
  if (askParty && party.text.trim().isEmpty) {
    if (context.mounted) showSnack(context, tr(context, 'Enter the dyer name.'), error: true);
    return null;
  }
  return _PieceDraft(party.text.trim(), design.text.trim(), colour.text.trim(), n,
      note.text.trim().isEmpty ? null : note.text.trim());
}

Future<int?> _numberDialog(BuildContext context,
    {required String title, required String label, required int initial}) async {
  final ctrl = TextEditingController(text: initial > 0 ? '$initial' : '');
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: label),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr(d, 'Save'))),
      ],
    ),
  );
  if (ok != true) return null;
  return int.tryParse(ctrl.text.trim());
}
