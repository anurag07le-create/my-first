import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:my_first/core/i18n.dart';
import '../../core/tokens.dart';
import '../../data/storage_repo.dart';
import '../../models/enums.dart';
import '../../models/lot.dart';
import '../../providers/providers.dart';
import '../common/photo_field.dart';
import '../common/widgets.dart';

const _sizes = ['S', 'M', 'L', 'XL', 'XXL'];

class NewLotScreen extends ConsumerStatefulWidget {
  const NewLotScreen({super.key});
  @override
  ConsumerState<NewLotScreen> createState() => _NewLotScreenState();
}

class _NewLotScreenState extends ConsumerState<NewLotScreen> {
  Uint8List? _bytes;
  final _challan = TextEditingController();
  final _design = TextEditingController();
  final _colourNames = [TextEditingController(), TextEditingController()];
  // [colourIdx][garment 0=top,1=pant][sizeIdx]
  final _qty = List.generate(
      2, (_) => List.generate(2, (_) => List.generate(5, (_) => TextEditingController())));
  String? _masterId;
  String? _topPattern;
  String? _pantPattern;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _challan.dispose();
    _design.dispose();
    for (final c in _colourNames) {
      c.dispose();
    }
    for (final a in _qty) {
      for (final b in a) {
        for (final c in b) {
          c.dispose();
        }
      }
    }
    super.dispose();
  }

  int _n(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;

  int _total(int colour, int garment) =>
      _qty[colour][garment].fold(0, (a, c) => a + _n(c));

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    String? err;
    final topPieces = _total(0, 0) + _total(1, 0);
    final pantPieces = _total(0, 1) + _total(1, 1);
    final colour2 = _colourNames[1].text.trim();
    if (_bytes == null) {
      err = tr(context, 'Please add a lot photo.');
    } else if (_challan.text.trim().isEmpty) {
      err = tr(context, 'Enter the challan number.');
    } else if (_design.text.trim().isEmpty) {
      err = tr(context, 'Enter the design number.');
    } else if (_masterId == null) {
      err = tr(context, 'Select the cutting master.');
    } else if (_colourNames[0].text.trim().isEmpty) {
      err = tr(context, 'Enter the name of Colour 1.');
    } else if (topPieces + pantPieces == 0) {
      err = tr(context, 'Enter at least one size quantity.');
    } else if (colour2.isEmpty && (_total(1, 0) + _total(1, 1)) > 0) {
      err = tr(context, 'Enter a name for Colour 2 or clear its quantities.');
    } else if (topPieces > 0 && _topPattern == null) {
      err = tr(context, 'Select a Top pattern (tops have quantities).');
    } else if (pantPieces > 0 && _pantPattern == null) {
      err = tr(context, 'Select a Pant pattern (pants have quantities).');
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }

    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final colours = <String>[_colourNames[0].text.trim()];
      if (colour2.isNotEmpty) colours.add(colour2);

      final groups = <LotDraftGroup>[];
      for (var ci = 0; ci < colours.length; ci++) {
        for (var g = 0; g < 2; g++) {
          final sizes = <String, int>{};
          for (var s = 0; s < _sizes.length; s++) {
            final q = _n(_qty[ci][g][s]);
            if (q > 0) sizes[_sizes[s]] = q;
          }
          if (sizes.isNotEmpty) {
            groups.add(LotDraftGroup(
              colour: colours[ci],
              type: g == 0 ? GarmentType.top : GarmentType.pant,
              sizes: sizes,
            ));
          }
        }
      }

      final path = await ref.read(storageRepo).upload(
            StorageRepo.lotBucket,
            _bytes!,
            'lots/${DateTime.now().millisecondsSinceEpoch}.jpg',
          );
      final draft = LotDraft(
        challanNo: _challan.text.trim(),
        designNo: _design.text.trim(),
        masterId: _masterId!,
        colours: colours,
        photoUrl: path,
        patternTop: topPieces > 0 ? _topPattern : null,
        patternPant: pantPieces > 0 ? _pantPattern : null,
        groups: groups,
      );
      await ref.read(lotsRepo).create(draft);
      ref.invalidate(duesProvider);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, tr(context, 'Lot created'));
    } on PostgrestException catch (e) {
      if (!mounted) return;
      final msg = e.code == '23505'
          ? tr(context, 'Challan or design number already used.')
          : e.message;
      setState(() => _error = msg);
      showSnack(context, msg, error: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Could not create lot: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _sizeRow(int colour, int garment) {
    return Row(
      children: [
        for (var s = 0; s < _sizes.length; s++) ...[
          if (s > 0) const HGap(Gap.xs),
          Expanded(
            child: TextField(
              controller: _qty[colour][garment][s],
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: _sizes[s],
                isDense: true,
                border: const OutlineInputBorder(),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _colourBlock(int ci) {
    final label = ci == 0 ? tr(context, 'Colour 1 *') : tr(context, 'Colour 2 (optional)');
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _colourNames[ci],
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          ),
          const VGap(Gap.md),
          Text(tr(context, 'Tops'), style: muted),
          const VGap(Gap.xs),
          _sizeRow(ci, 0),
          const VGap(Gap.md),
          Text(tr(context, 'Pants'), style: muted),
          const VGap(Gap.xs),
          _sizeRow(ci, 1),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final workers = ref.watch(workersProvider).valueOrNull ?? const [];
    final masters = workers.where((w) => w.isActive && w.types.contains(WorkType.cut)).toList();
    final patterns = ref.watch(patternsProvider).valueOrNull ?? const [];
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'New lot'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Gap.lg),
          children: [
            PhotoField(label: tr(context, 'Lot photo'), onChanged: (b) => _bytes = b),
            const VGap(Gap.lg),
            TextField(
              controller: _challan,
              decoration: InputDecoration(
                  labelText: tr(context, 'Challan number *'), border: const OutlineInputBorder()),
            ),
            const VGap(Gap.md),
            TextField(
              controller: _design,
              decoration: InputDecoration(
                  labelText: tr(context, 'Design number *'), border: const OutlineInputBorder()),
            ),
            const VGap(Gap.md),
            DropdownButtonFormField<String>(
              value: _masterId,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: tr(context, 'Cutting master *'), border: const OutlineInputBorder()),
              items: [
                for (final w in masters)
                  DropdownMenuItem(value: w.id, child: Text(w.fullName)),
              ],
              onChanged: (v) => setState(() => _masterId = v),
            ),
            const VGap(Gap.md),
            DropdownButtonFormField<String?>(
              value: _topPattern,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: tr(context, 'Top pattern'), border: const OutlineInputBorder()),
              items: [
                DropdownMenuItem<String?>(value: null, child: Text(tr(context, 'None'))),
                for (final p in patterns)
                  DropdownMenuItem<String?>(value: p.id, child: Text(p.name)),
              ],
              onChanged: (v) => setState(() => _topPattern = v),
            ),
            const VGap(Gap.md),
            DropdownButtonFormField<String?>(
              value: _pantPattern,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: tr(context, 'Pant pattern'), border: const OutlineInputBorder()),
              items: [
                DropdownMenuItem<String?>(value: null, child: Text(tr(context, 'None'))),
                for (final p in patterns)
                  DropdownMenuItem<String?>(value: p.id, child: Text(p.name)),
              ],
              onChanged: (v) => setState(() => _pantPattern = v),
            ),
            SectionTitle(tr(context, 'Colours & quantities')),
            _colourBlock(0),
            const VGap(Gap.md),
            _colourBlock(1),
            const VGap(Gap.lg),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: Text(_error!, style: TextStyle(color: scheme.error, fontWeight: FontWeight.w600)),
              ),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5))
                    : Text(tr(context, 'Create lot')),
              ),
            ),
            const VGap(Gap.xl),
          ],
        ),
      ),
    );
  }
}
