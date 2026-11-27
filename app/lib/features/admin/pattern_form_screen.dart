import 'package:my_first/core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_first/core/ids.dart';
import 'package:my_first/core/supabase.dart';
import 'package:my_first/core/tokens.dart';
import 'package:my_first/features/common/widgets.dart';
import 'package:my_first/models/pattern.dart';
import 'package:my_first/providers/providers.dart';

const _depts = <(String, String)>[
  ('cut', 'Cutting'),
  ('stitch', 'Stitching'),
  ('trim', 'Thread trimming'),
  ('iron', 'Ironing & packing'),
];
const _garments = <(String, String)>[('top', 'Tops'), ('pant', 'Pants')];

/// Create or edit a rate pattern.
class PatternFormScreen extends ConsumerStatefulWidget {
  final String? patternId;
  const PatternFormScreen({super.key, this.patternId});

  @override
  ConsumerState<PatternFormScreen> createState() => _PatternFormScreenState();
}

class _PatternFormScreenState extends ConsumerState<PatternFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final Map<String, TextEditingController> _rate = {
    for (final d in _depts)
      for (final g in _garments) '${d.$1}_${g.$1}': TextEditingController(),
  };
  RatePattern? _existing;
  bool _loaded = false;
  bool _busy = false;
  String? _rateError;

  bool get _editing => widget.patternId != null;

  @override
  void dispose() {
    _name.dispose();
    for (final c in _rate.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _fmt(num n) => n == n.roundToDouble() ? n.toInt().toString() : n.toString();

  void _preload(List<RatePattern> list) {
    if (_loaded) return;
    _loaded = true;
    if (!_editing) return;
    for (final p in list) {
      if (p.id == widget.patternId) {
        _existing = p;
        _name.text = p.name;
        p.rates.forEach((k, v) {
          if (v > 0) _rate[k]?.text = _fmt(v);
        });
        break;
      }
    }
  }

  num _val(String key) => num.tryParse(_rate[key]!.text.trim()) ?? 0;

  Future<void> _save() async {
    if (_busy) return;
    final valid = _formKey.currentState!.validate();
    final rates = <String, num>{};
    for (final k in _rate.keys) {
      final v = _val(k);
      if (v > 0) rates[k] = v;
    }
    setState(() => _rateError = rates.isEmpty ? tr(context, 'Enter at least one rate above 0') : null);
    if (!valid || rates.isEmpty) return;

    setState(() => _busy = true);
    try {
      final all = ref.read(patternsProvider).valueOrNull ?? const <RatePattern>[];
      var workshopId = _existing?.workshopId ??
          (all.isNotEmpty ? all.first.workshopId : '');
      if (workshopId.isEmpty) {
        workshopId =
            (await sb.from('workshops').select('id').limit(1).maybeSingle())?['id'] as String? ?? '';
      }
      final p = RatePattern(
        id: _existing?.id ?? newUuid(),
        workshopId: workshopId,
        name: _name.text.trim(),
        rates: rates,
      );
      await ref.read(patternsRepo).upsert(p);
      if (!mounted) return;
      final nav = Navigator.of(context);
      showSnack(context, _editing ? tr(context, 'Pattern updated') : tr(context, 'Pattern created'));
      nav.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, '${tr(context, 'Could not save')}: $e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(patternsProvider);
    final scheme = Theme.of(context).colorScheme;
    final title = _editing ? tr(context, 'Edit pattern') : tr(context, 'Create a pattern');

    if (_editing && !_loaded) {
      return async.when(
        loading: () => Scaffold(appBar: AppBar(title: Text(title)), body: const LoadingView()),
        error: (e, _) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: ErrorView(message: '${tr(context, 'Could not load pattern.')}\n$e'),
        ),
        data: (list) {
          _preload(list);
          return _form(title, list, scheme);
        },
      );
    }
    _loaded = true;
    return _form(title, async.valueOrNull ?? const [], scheme);
  }

  Widget _form(String title, List<RatePattern> all, ColorScheme scheme) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(Gap.lg),
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: tr(context, 'Pattern name'),
                  hintText: tr(context, 'e.g. Standard kurta set'),
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final n = (v ?? '').trim();
                  if (n.isEmpty) return tr(context, 'Enter a name');
                  final dup = all.any((p) =>
                      p.id != _existing?.id && p.name.trim().toLowerCase() == n.toLowerCase());
                  if (dup) return tr(context, 'A pattern with this name already exists');
                  return null;
                },
              ),
              SectionTitle(tr(context, 'Rate per piece (₹)')),
              Row(
                children: [
                  const Expanded(flex: 3, child: SizedBox()),
                  for (final g in _garments) ...[
                    const HGap(Gap.sm),
                    Expanded(
                      flex: 2,
                      child: Text(tr(context, g.$2),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ],
              ),
              const VGap(Gap.sm),
              for (final d in _depts) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 3, child: Text(tr(context, d.$2), style: theme.textTheme.bodyMedium)),
                    for (final g in _garments) ...[
                      const HGap(Gap.sm),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _rate['${d.$1}_${g.$1}'],
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textAlign: TextAlign.center,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                          ],
                          decoration: const InputDecoration(
                            hintText: '0',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const VGap(Gap.md),
              ],
              if (_rateError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.sm),
                  child: Text(_rateError!, style: const TextStyle(color: AppColors.danger)),
                ),
              Text(tr(context, 'Leave a rate blank or 0 if that work is not paid for this garment.'),
                  style: TextStyle(color: scheme.onSurfaceVariant)),
              const VGap(Gap.xl),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _busy ? null : _save,
                  child: _busy
                      ? const SizedBox(
                          width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                      : Text(tr(context, 'Save pattern')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
