import 'package:my_first/core/i18n.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/ids.dart';
import 'package:my_first/core/supabase.dart';
import 'package:my_first/core/tokens.dart';
import 'package:my_first/data/storage_repo.dart';
import 'package:my_first/features/common/photo_field.dart';
import 'package:my_first/features/common/supa_image.dart';
import 'package:my_first/features/common/widgets.dart';
import 'package:my_first/models/enums.dart';
import 'package:my_first/models/worker.dart';
import 'package:my_first/providers/providers.dart';

/// Add / edit a worker.
class WorkerFormScreen extends ConsumerStatefulWidget {
  final String? workerId;
  const WorkerFormScreen({super.key, this.workerId});

  @override
  ConsumerState<WorkerFormScreen> createState() => _WorkerFormScreenState();
}

class _WorkerFormScreenState extends ConsumerState<WorkerFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _alt = TextEditingController();
  final _aadhaar = TextEditingController();
  final Set<WorkType> _types = {};

  static const _rateDepts = <String, String>{
    'cut': 'Cut',
    'stitch': 'Stitch',
    'trim': 'Trim',
    'iron': 'Iron',
  };
  static const _rateGarments = <String, String>{'top': 'Top', 'pant': 'Pant'};
  final Map<String, TextEditingController> _rates = {
    for (final d in _rateDepts.keys)
      for (final g in _rateGarments.keys) '${d}_$g': TextEditingController(),
  };

  Worker? _existing;
  Uint8List? _photo;
  bool _photoMissing = false;
  bool _typesMissing = false;
  bool _busy = false;
  bool _loading = false;

  bool get _isEdit => widget.workerId != null;

  /// Any type other than cutting needs private details (alt mobile, Aadhaar).
  bool get _needsPrivate => _types.any((t) => t != WorkType.cut);

  @override
  void initState() {
    super.initState();
    if (_isEdit) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final id = widget.workerId!;
      var list = ref.read(workersProvider).valueOrNull;
      list ??= await ref.read(workersRepo).all();
      Worker? w;
      for (final x in list) {
        if (x.id == id) w = x;
      }
      final priv = await ref.read(workersRepo).private(id);
      if (!mounted) return;
      setState(() {
        _existing = w;
        if (w != null) {
          _name.text = w.fullName;
          _mobile.text = w.mobile;
          _types
            ..clear()
            ..addAll(w.types);
        }
        _alt.text = w?.alterNo ?? '';
        _aadhaar.text = _digits(priv?.aadhaar ?? '');
        for (final c in _rates.values) {
          c.clear();
        }
        priv?.rates.forEach((k, v) {
          final c = _rates[k];
          if (c != null && v > 0) {
            c.text = v == v.roundToDouble() ? v.round().toString() : v.toString();
          }
        });
      });
    } catch (e) {
      if (mounted) showSnack(context, '${tr(context, 'Could not load person')}: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _alt.dispose();
    _aadhaar.dispose();
    for (final c in _rates.values) {
      c.dispose();
    }
    super.dispose();
  }

  static String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

  static String _maskAadhaar(String digits) =>
      digits.length == 12 ? 'XXXX XXXX ${digits.substring(8)}' : digits;

  Future<void> _save() async {
    final formOk = _formKey.currentState!.validate();
    final photoOk = _isEdit || _photo != null;
    final typesOk = _types.isNotEmpty;
    setState(() {
      _photoMissing = !photoOk;
      _typesMissing = !typesOk;
    });
    if (!formOk || !photoOk || !typesOk) return;

    setState(() => _busy = true);
    try {
      final id = _existing?.id ?? newUuid();
      var photoPath = _existing?.photoUrl ?? '';
      if (_photo != null) {
        photoPath = await ref
            .read(storageRepo)
            .upload(StorageRepo.workerBucket, _photo!, 'workers/$id.jpg');
      }

      final types = WorkType.values.where(_types.contains).toList();
      final alterNo = _alt.text.trim().isEmpty ? null : _alt.text.trim();
      final Worker worker;
      if (_existing != null) {
        worker = _existing!.copyWith(
          fullName: _name.text.trim(),
          mobile: _mobile.text.trim(),
          photoUrl: photoPath,
          types: types,
          alterNo: alterNo,
        );
      } else {
        var wsId = ref.read(workersProvider).valueOrNull?.firstOrNull?.workshopId ?? '';
        if (wsId.isEmpty) {
          wsId = (await sb.from('workshops').select('id').limit(1).maybeSingle())?['id']
                  as String? ??
              '';
        }
        worker = Worker(
          id: id,
          workshopId: wsId,
          fullName: _name.text.trim(),
          mobile: _mobile.text.trim(),
          photoUrl: photoPath,
          types: types,
          alterNo: alterNo,
        );
      }

      final aad = _digits(_aadhaar.text);
      final rates = <String, num>{};
      _rates.forEach((k, c) {
        final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
        if (v != null && v > 0) rates[k] = v;
      });
      final priv = WorkerPrivate(
        workerId: id,
        aadhaar: _needsPrivate && aad.isNotEmpty ? aad : null,
        rates: rates,
      );
      await ref.read(workersRepo).upsert(worker, priv: priv);

      if (!mounted) return;
      final name = worker.fullName;
      final messenger = context;
      Navigator.pop(context);
      showSnack(messenger, _isEdit ? 'Updated $name' : 'Added $name');
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, '${tr(context, 'Could not save')}: $e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final aad = _digits(_aadhaar.text);
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? tr(context, 'Edit person') : tr(context, 'Add person'))),
      body: _loading
          ? const LoadingView()
          : SafeArea(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(Gap.lg),
                  children: [
                    if (_isEdit && (_existing?.photoUrl.isNotEmpty ?? false)) ...[
                      Text(tr(context, 'Current photo'),
                          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
                      const VGap(Gap.xs),
                      Center(
                        child: SupaImage(
                          bucket: StorageRepo.workerBucket,
                          path: _existing!.photoUrl,
                          width: 96,
                          height: 96,
                          radius: 48,
                        ),
                      ),
                      const VGap(Gap.md),
                    ],
                    PhotoField(
                      label: _isEdit ? tr(context, 'Replace photo (optional)') : tr(context, 'Worker photo'),
                      required: !_isEdit,
                      onChanged: (b) => setState(() {
                        _photo = b;
                        if (b != null) _photoMissing = false;
                      }),
                    ),
                    if (_photoMissing)
                      Padding(
                        padding: const EdgeInsets.only(top: Gap.xs),
                        child: Text(tr(context, 'A photo is required'),
                            style: TextStyle(color: scheme.error, fontSize: 12)),
                      ),
                    const VGap(Gap.lg),
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(labelText: tr(context, 'Name *')),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? tr(context, 'Enter a name') : null,
                    ),
                    const VGap(Gap.md),
                    TextFormField(
                      controller: _mobile,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(labelText: tr(context, 'Mobile number *')),
                      validator: (v) =>
                          _digits(v ?? '').length < 7 ? tr(context, 'Enter a valid mobile number') : null,
                    ),
                    const VGap(Gap.md),
                    TextFormField(
                      controller: _alt,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: tr(context, 'Alter number'),
                        helperText: tr(context, 'Unique ID to identify this worker'),
                      ),
                    ),
                    SectionTitle(tr(context, 'Work types *')),
                    Wrap(
                      spacing: Gap.sm,
                      runSpacing: Gap.sm,
                      children: [
                        for (final t in WorkType.values)
                          FilterChip(
                            label: Text(t.label),
                            selected: _types.contains(t),
                            onSelected: (s) => setState(() {
                              s ? _types.add(t) : _types.remove(t);
                              if (_types.isNotEmpty) _typesMissing = false;
                            }),
                          ),
                      ],
                    ),
                    if (_typesMissing)
                      Padding(
                        padding: const EdgeInsets.only(top: Gap.xs),
                        child: Text(tr(context, 'Select at least one work type'),
                            style: TextStyle(color: scheme.error, fontSize: 12)),
                      ),
                    if (_needsPrivate) ...[
                      SectionTitle(tr(context, 'Private details')),
                      TextFormField(
                        controller: _aadhaar,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(12),
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: tr(context, 'Aadhaar (12 digits)'),
                          helperText: aad.length == 12 ? _maskAadhaar(aad) : null,
                        ),
                        validator: (v) {
                          final d = _digits(v ?? '');
                          if (d.isEmpty) return null;
                          return d.length == 12 ? null : tr(context, 'Aadhaar must be 12 digits');
                        },
                      ),
                    ],
                    if (_types.isNotEmpty) ...[
                      const VGap(Gap.lg),
                      Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: Theme(
                          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            initiallyExpanded: _rates.values.any((c) => c.text.isNotEmpty),
                            tilePadding: const EdgeInsets.symmetric(horizontal: Gap.md),
                            childrenPadding:
                                const EdgeInsets.fromLTRB(Gap.md, 0, Gap.md, Gap.md),
                            expandedCrossAxisAlignment: CrossAxisAlignment.start,
                            title: Text(tr(context, 'Custom rates (optional)'),
                                style: TextStyle(fontWeight: FontWeight.w700)),
                            children: [
                              Text(tr(context, 'Leave blank to use the normal lot rate.'),
                                  style: TextStyle(
                                      color: scheme.onSurfaceVariant, fontSize: 13)),
                              const VGap(Gap.md),
                              for (final d in _rateDepts.entries) ...[
                                Row(
                                  children: [
                                    for (final g in _rateGarments.entries) ...[
                                      if (g.key != _rateGarments.keys.first)
                                        const SizedBox(width: Gap.sm),
                                      Expanded(
                                        child: TextFormField(
                                          controller: _rates['${d.key}_${g.key}'],
                                          keyboardType: const TextInputType.numberWithOptions(
                                              decimal: true),
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                                RegExp(r'[0-9.]')),
                                          ],
                                          textInputAction: TextInputAction.next,
                                          decoration: InputDecoration(
                                            labelText: '${d.value} - ${g.value}',
                                            prefixText: '₹ ',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const VGap(Gap.sm),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                    const VGap(Gap.xl),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: _busy ? null : _save,
                        child: _busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5))
                            : Text(_isEdit ? tr(context, 'Save changes') : tr(context, 'Add person')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
