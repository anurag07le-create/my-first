import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/tokens.dart';
import '../../models/shop.dart';
import '../../providers/providers.dart';
import '../common/widgets.dart';
import '../handwork/handwork_screen.dart';
import 'shop_dupatta_screen.dart';

class ShopMoreScreen extends ConsumerWidget {
  const ShopMoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prof = ref.watch(profileProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'More'))),
      body: ListView(
        children: [
          ListTile(
            leading: Icon(Icons.back_hand_outlined, color: Theme.of(context).colorScheme.primary),
            title: Text(tr(context, 'Add-on work'),
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(tr(context, 'Unassigned challans + outside / jobber work')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HandworkScreen())),
          ),
          ListTile(
            leading: Icon(Icons.dry_cleaning_outlined, color: Theme.of(context).colorScheme.primary),
            title: Text(tr(context, 'Dupatta'),
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(tr(context, 'Dupatta stock, dying & attaching to challans')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShopDupattaScreen())),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.category_outlined),
            title: Text(tr(context, 'Fabric types')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FabricTypesScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.straighten_outlined),
            title: Text(tr(context, 'Cut patterns')),
            subtitle: Text(tr(context, 'Cutting styles (top + bottom cut) for challans')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CutPatternsScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.content_cut),
            title: Text(tr(context, 'Cutting masters / jobbers')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const JobbersScreen())),
          ),
          if (prof?.canEditShopSettings ?? false)
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(tr(context, 'Challan header & rules')),
              subtitle: Text(tr(context, 'Challan number series + firm letterhead')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShopSettingsScreen())),
            ),
          const Divider(),
          if (prof?.canFactory ?? false)
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: Text(tr(context, 'Switch section')),
              subtitle: Text(tr(context, 'Go to Factory')),
              onTap: () => ref.read(sideProvider.notifier).state = null,
            ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(tr(context, 'Sign out')),
            onTap: () => ref.read(authRepo).signOut(),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------------
class FabricTypesScreen extends ConsumerWidget {
  const FabricTypesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fabrics = ref.watch(fabricTypesProvider).valueOrNull ?? const [];
    final tops = fabrics.where((f) => f.isTop).toList();
    final bottoms = fabrics.where((f) => !f.isTop).toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Fabric types'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'Add fabric')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          SectionTitle(tr(context, 'Top material')),
          for (final f in tops) _row(context, ref, f),
          if (tops.isEmpty) _emptyRow(context),
          SectionTitle(tr(context, 'Bottom material')),
          for (final f in bottoms) _row(context, ref, f),
          if (bottoms.isEmpty) _emptyRow(context),
        ],
      ),
    );
  }

  Widget _emptyRow(BuildContext c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(tr(c, 'None yet.'), style: TextStyle(color: Theme.of(c).colorScheme.onSurfaceVariant)),
      );

  Widget _row(BuildContext context, WidgetRef ref, FabricType f) => Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          title: Text(f.name),
          trailing: !(ref.watch(profileProvider).valueOrNull?.isAdmin ?? false)
              ? null
              : IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (d) => AlertDialog(
                        title: Text(tr(d, 'Delete fabric?')),
                        content: Text(f.name),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
                          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr(d, 'Delete'))),
                        ],
                      ),
                    );
                    if (ok == true) await ref.read(shopRepo).deleteFabricType(f.id);
                  },
                ),
        ),
      );

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    String cat = 'top';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => AlertDialog(
          title: Text(tr(d, 'Add fabric')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: tr(d, 'Fabric name'))),
            const VGap(Gap.md),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'top', label: Text(tr(d, 'Top'))),
                ButtonSegment(value: 'bottom', label: Text(tr(d, 'Bottom'))),
              ],
              selected: {cat},
              onSelectionChanged: (s) => setS(() => cat = s.first),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr(d, 'Add'))),
          ],
        ),
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      await ref.read(shopRepo).addFabricType(name.text.trim(), cat);
    }
  }
}

// --------------------------------------------------------------------------
// --------------------------------------------------------------------------
/// Reusable cutting styles (name + top cut + bottom cut), applied to any fabric
/// on a challan.
class CutPatternsScreen extends ConsumerWidget {
  const CutPatternsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final patterns = ref.watch(cutPatternsProvider).valueOrNull ?? const [];
    final isAdmin = ref.watch(profileProvider).valueOrNull?.isAdmin ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Cut patterns'))),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => _add(context, ref),
              icon: const Icon(Icons.add),
              label: Text(tr(context, 'Add pattern')),
            )
          : null,
      body: patterns.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Gap.xl),
                child: Text(tr(context, 'No cut patterns yet. Tap “Add pattern”.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(Gap.lg),
              children: [
                for (final p in patterns)
                  Card(
                    margin: const EdgeInsets.only(bottom: Gap.sm),
                    child: ListTile(
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                          '${tr(context, 'Top')}: ${p.topCut ?? '-'}  ·  ${tr(context, 'Bottom')}: ${p.bottomCut ?? '-'}  ${tr(context, 'm/pc')}'),
                      trailing: !isAdmin
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                              onPressed: () => ref.read(shopRepo).deleteCutPattern(p.id),
                            ),
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final top = TextEditingController();
    final bottom = TextEditingController();
    final fmt = [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))];
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr(d, 'Add cut pattern')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: tr(d, 'Style / pattern name'))),
          const VGap(Gap.sm),
          TextField(
              controller: top,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: fmt,
              decoration: InputDecoration(labelText: tr(d, 'Top cut (m/pc)'), hintText: '1.40')),
          const VGap(Gap.sm),
          TextField(
              controller: bottom,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: fmt,
              decoration: InputDecoration(labelText: tr(d, 'Bottom cut (m/pc)'), hintText: '1.45')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr(d, 'Add'))),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      await ref.read(shopRepo).addCutPattern(name.text.trim(),
          topCut: num.tryParse(top.text.trim()), bottomCut: num.tryParse(bottom.text.trim()));
    }
  }
}

// --------------------------------------------------------------------------
class JobbersScreen extends ConsumerWidget {
  const JobbersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobbers = ref.watch(jobbersProvider).valueOrNull ?? const [];
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Cutting masters / jobbers'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: Text(tr(context, 'Add jobber')),
      ),
      body: jobbers.isEmpty
          ? EmptyState(icon: Icons.content_cut, title: tr(context, 'No jobbers yet.'))
          : ListView(
              padding: const EdgeInsets.all(Gap.lg),
              children: [
                for (final j in jobbers)
                  Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      title: Text(j.name),
                      subtitle: (j.gst?.isNotEmpty == true || j.mobile?.isNotEmpty == true)
                          ? Text([if (j.mobile?.isNotEmpty == true) j.mobile, if (j.gst?.isNotEmpty == true) 'GST ${j.gst}'].join(' · '))
                          : null,
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final gst = TextEditingController();
    final mob = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr(d, 'Add jobber')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: tr(d, 'Name'))),
          TextField(controller: gst, decoration: InputDecoration(labelText: tr(d, 'GST number (optional)'))),
          TextField(controller: mob, decoration: InputDecoration(labelText: tr(d, 'Mobile (optional)'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr(d, 'Add'))),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      await ref.read(shopRepo).addJobber(name.text.trim(), gst: gst.text, mobile: mob.text);
    }
  }
}

// --------------------------------------------------------------------------
class ShopSettingsScreen extends ConsumerStatefulWidget {
  const ShopSettingsScreen({super.key});
  @override
  ConsumerState<ShopSettingsScreen> createState() => _ShopSettingsScreenState();
}

class _ShopSettingsScreenState extends ConsumerState<ShopSettingsScreen> {
  final _firm = TextEditingController();
  final _addr = TextEditingController();
  final _gst = TextEditingController();
  final _mobile = TextEditingController();
  final _terms = TextEditingController();
  final _challanNext = TextEditingController();
  bool _loaded = false;
  bool _busy = false;

  @override
  void dispose() {
    _firm.dispose();
    _addr.dispose();
    _gst.dispose();
    _mobile.dispose();
    _terms.dispose();
    _challanNext.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(shopSettingsProvider).valueOrNull;
    if (s != null && !_loaded) {
      _loaded = true;
      _firm.text = s.firm;
      _addr.text = s.address;
      _gst.text = s.firmGst;
      _mobile.text = s.firmMobile;
      _terms.text = s.terms;
      _challanNext.text = '${s.challanNext}';
    }
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Challan header & rules'))),
      body: ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          TextField(controller: _firm, decoration: InputDecoration(labelText: tr(context, 'Firm name'), border: const OutlineInputBorder())),
          const VGap(Gap.md),
          TextField(controller: _addr, maxLines: 2, decoration: InputDecoration(labelText: tr(context, 'Address'), border: const OutlineInputBorder())),
          const VGap(Gap.md),
          TextField(controller: _gst, decoration: InputDecoration(labelText: tr(context, 'Firm GST number'), border: const OutlineInputBorder())),
          const VGap(Gap.md),
          TextField(controller: _mobile, decoration: InputDecoration(labelText: tr(context, 'Firm mobile'), border: const OutlineInputBorder())),
          const VGap(Gap.md),
          TextField(
            controller: _challanNext,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: tr(context, 'Next challan number'),
              helperText: tr(context, 'New challans auto-number from here'),
              border: const OutlineInputBorder(),
            ),
          ),
          const VGap(Gap.md),
          TextField(controller: _terms, minLines: 5, maxLines: 10, decoration: InputDecoration(labelText: tr(context, 'Rules printed on the challan'), border: const OutlineInputBorder())),
          const VGap(Gap.lg),
          GradientButton(
            label: tr(context, 'Save'),
            busy: _busy,
            onPressed: _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    try {
                      await ref.read(shopRepo).saveSettings(ShopSettings(
                            firm: _firm.text.trim(),
                            address: _addr.text.trim(),
                            firmGst: _gst.text.trim(),
                            firmMobile: _mobile.text.trim(),
                            terms: _terms.text,
                            challanNext: int.tryParse(_challanNext.text.trim()) ?? 1,
                          ));
                      ref.invalidate(shopSettingsProvider);
                      if (mounted) {
                        showSnack(context, tr(context, 'Saved'));
                        Navigator.pop(context);
                      }
                    } finally {
                      if (mounted) setState(() => _busy = false);
                    }
                  },
          ),
        ],
      ),
    );
  }
}
