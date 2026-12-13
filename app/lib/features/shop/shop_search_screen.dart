import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/format.dart';
import '../../core/tokens.dart';
import '../../models/lot.dart';
import '../../models/shop.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';
import 'challan_pdf.dart';

/// A search button for a shop AppBar. Opens the global shop search.
Widget shopSearchButton(BuildContext context) => IconButton(
      icon: const Icon(Icons.search),
      tooltip: tr(context, 'Search'),
      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShopSearchScreen())),
    );

/// Search anything in the shop — challan number, party bill number, design
/// number, party, jobber, fabric, colour or a factory lot — in one place.
class ShopSearchScreen extends ConsumerStatefulWidget {
  const ShopSearchScreen({super.key});
  @override
  ConsumerState<ShopSearchScreen> createState() => _ShopSearchScreenState();
}

class _ShopSearchScreenState extends ConsumerState<ShopSearchScreen> {
  final _ctrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  bool _hit(String? s) => s != null && s.toLowerCase().contains(_q);

  @override
  Widget build(BuildContext context) {
    final q = _q;
    final challans = ref.watch(shopChallansProvider).valueOrNull ?? const <RawChallan>[];
    final lots = ref.watch(shopLotsProvider).valueOrNull ?? const <RawLot>[];
    final jobbers = ref.watch(jobbersProvider).valueOrNull ?? const <RawJobber>[];
    final fabrics = ref.watch(fabricTypesProvider).valueOrNull ?? const <FabricType>[];
    final factoryLots = ref.watch(lotsProvider).valueOrNull ?? const <Lot>[];

    final chHits = q.isEmpty
        ? <RawChallan>[]
        : challans.where((c) => _hit(c.challanNo) || _hit(c.designNo) || _hit(c.jobber?.name)).take(20).toList();
    final inwHits = q.isEmpty
        ? <RawLot>[]
        : lots
            .where((l) =>
                _hit(l.colour) ||
                _hit(l.inward?.party) ||
                _hit(l.inward?.partyBillNo) ||
                _hit(l.inward?.partyChallanNo) ||
                _hit(l.fabric?.name))
            .take(20)
            .toList();
    final jobHits = q.isEmpty ? <RawJobber>[] : jobbers.where((j) => _hit(j.name)).take(10).toList();
    final fabHits = q.isEmpty ? <FabricType>[] : fabrics.where((f) => _hit(f.name)).take(10).toList();
    final lotHits = q.isEmpty
        ? <Lot>[]
        : factoryLots
            .where((l) => _hit('${l.lotNo}') || _hit(l.challanNo) || _hit(l.designNo) || l.colours.any(_hit))
            .take(15)
            .toList();

    final anyHit = chHits.isNotEmpty || inwHits.isNotEmpty || jobHits.isNotEmpty || fabHits.isNotEmpty || lotHits.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: tr(context, 'Search challan no, bill no, design, party…'),
            border: InputBorder.none,
          ),
        ),
        actions: [
          if (_q.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () => setState(() {
                _ctrl.clear();
                _q = '';
              }),
            ),
        ],
      ),
      body: q.isEmpty
          ? EmptyState(
              icon: Icons.search,
              title: tr(context, 'Search anything'),
              subtitle: tr(context, 'Type a challan no, bill no, design number or name…'),
            )
          : !anyHit
              ? EmptyState(icon: Icons.search_off, title: tr(context, 'No matches'))
              : ListView(
                  padding: const EdgeInsets.all(Gap.lg),
                  children: [
                    if (chHits.isNotEmpty) ...[
                      SectionTitle('${tr(context, 'Challans')} (${chHits.length})'),
                      for (final c in chHits) _challanCard(context, c),
                    ],
                    if (inwHits.isNotEmpty) ...[
                      SectionTitle('${tr(context, 'Stock inward')} (${inwHits.length})'),
                      for (final l in inwHits) _inwardCard(context, l),
                    ],
                    if (lotHits.isNotEmpty) ...[
                      SectionTitle('${tr(context, 'Factory lots')} (${lotHits.length})'),
                      for (final l in lotHits) _lotTile(context, l),
                    ],
                    if (jobHits.isNotEmpty) ...[
                      SectionTitle('${tr(context, 'Cutting masters / jobbers')} (${jobHits.length})'),
                      for (final j in jobHits) _simpleTile(context, Icons.content_cut, j.name, [if (j.mobile?.isNotEmpty == true) j.mobile!, if (j.gst?.isNotEmpty == true) 'GST ${j.gst}'].join(' · ')),
                    ],
                    if (fabHits.isNotEmpty) ...[
                      SectionTitle('${tr(context, 'Fabric types')} (${fabHits.length})'),
                      for (final f in fabHits) _simpleTile(context, Icons.category_outlined, f.name, f.isTop ? tr(context, 'Top') : tr(context, 'Bottom')),
                    ],
                    const VGap(80),
                  ],
                ),
    );
  }

  Widget _challanCard(BuildContext context, RawChallan c) {
    final who = c.isFactory ? tr(context, 'Factory') : (c.jobber?.name ?? '—');
    final status = c.closed ? tr(context, 'Closed') : tr(context, 'Open');
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(child: Text('${tr(context, 'Challan')} ${c.challanNo ?? '–'}', style: const TextStyle(fontWeight: FontWeight.w800))),
            StatusPill(status, fg: c.closed ? AppColors.success : Theme.of(context).colorScheme.onSurfaceVariant, bg: Theme.of(context).colorScheme.surfaceContainerHighest),
          ]),
          const VGap(2),
          Text('${dateOnly(c.chDate)} · $who · ${tr(context, 'Design')} ${c.designNo?.isNotEmpty == true ? c.designNo : '–'} · ${c.piecesSent} ${tr(context, 'pcs')}',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
          const VGap(Gap.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => sharePdf(context, ref, c),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: Text(tr(context, 'Challan PDF')),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _inwardCard(BuildContext context, RawLot l) {
    final inw = l.inward;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(child: Text('${l.fabric?.name ?? tr(context, 'Fabric')} · ${l.colour.isEmpty ? tr(context, 'Colour') : l.colour}', style: const TextStyle(fontWeight: FontWeight.w700))),
            Text('${metres(l.metres)} m', style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
          const VGap(2),
          Text('${dateOnly(inw?.inwDate)} · ${inw?.party?.isNotEmpty == true ? inw!.party : tr(context, 'No party')} · ${tr(context, 'Bill')} ${inw?.partyBillNo ?? '–'}',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
        ]),
      ),
    );
  }

  Widget _lotTile(BuildContext context, Lot l) => _simpleTile(
        context,
        Icons.layers_outlined,
        '${tr(context, 'Lot')} ${l.lotNo} · ${l.challanNo}',
        '${tr(context, 'Design')} ${l.designNo}${l.colours.isNotEmpty ? ' · ${l.colours.join(', ')}' : ''}',
      );

  Widget _simpleTile(BuildContext context, IconData icon, String title, String subtitle) => Padding(
        padding: const EdgeInsets.only(bottom: Gap.sm),
        child: AppCard(
          child: Row(children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const HGap(Gap.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (subtitle.isNotEmpty) Text(subtitle, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
              ]),
            ),
          ]),
        ),
      );
}
