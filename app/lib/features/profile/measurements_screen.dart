import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/tokens.dart';

/// Body measurements: optional, private, never judged. Values only feed size
/// comparisons against real charts.
class MeasurementsScreen extends ConsumerStatefulWidget {
  const MeasurementsScreen({super.key});
  @override
  ConsumerState<MeasurementsScreen> createState() => _MeasurementsState();
}

class _MeasurementsState extends ConsumerState<MeasurementsScreen> {
  final Map<String, TextEditingController> _c = {};
  final Set<String> _initial = {};
  bool _loaded = false, _saving = false;
  String _unit = 'cm';

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(Catalog cat, List<Json> current) {
    if (_loaded) return;
    _loaded = true;
    for (final m in cat.measurements) {
      final cur = current.where((x) => x['key'] == m.key).firstOrNull;
      _c[m.key] = TextEditingController(text: cur == null ? '' : _fmt(cur['value'] as num));
      if (cur != null) _initial.add(m.key);
    }
  }

  String _fmt(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1).replaceAll('.', ',');

  Future<void> _save(Catalog cat) async {
    final list = <Json>[];
    final remove = <String>[];
    for (final m in cat.measurements) {
      final raw = _c[m.key]!.text.trim().replaceAll(',', '.');
      if (raw.isEmpty) {
        if (_initial.contains(m.key)) remove.add(m.key);
        continue;
      }
      final v = double.tryParse(raw);
      if (v == null || v <= 0 || v >= 400) {
        showMessage(context, 'Confira o valor de ${m.label}.');
        return;
      }
      final baseUnit = m.extra['unit'] as String? ?? 'cm';
      list.add({'key': m.key, 'value': v, 'unit': baseUnit == 'kg' ? 'kg' : _unit});
    }
    setState(() => _saving = true);
    try {
      await ref.read(apiProvider).put('/me/measurements', {'measurements': list, 'remove_keys': remove});
      ref.invalidate(measurementsProvider);
      if (!mounted) return;
      showMessage(context, 'Medidas salvas.');
      context.pop();
    } catch (e) {
      if (mounted) showMessage(context, ApiClient.toApiException(e).message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cat = ref.watch(catalogProvider);
    final cur = ref.watch(measurementsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Medidas')),
      body: AsyncView<Catalog>(
        value: cat,
        data: (c) => AsyncView<List<Json>>(
          value: cur,
          onRetry: () => ref.invalidate(measurementsProvider),
          data: (list) {
            _load(c, list);
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, Space.md, 20, 120),
                  children: [
                    const Notice(
                      'Tudo aqui é opcional e privado. Usamos as medidas apenas para comparar com tabelas reais das marcas — '
                      'nunca para comentar sobre o seu corpo. Você pode apagar a qualquer momento.',
                    ),
                    const SizedBox(height: Space.lg),
                    Row(
                      children: [
                        Text('Unidade', style: t.titleSmall),
                        const Spacer(),
                        SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: 'cm', label: Text('cm')),
                            ButtonSegment(value: 'in', label: Text('polegadas')),
                          ],
                          selected: {_unit},
                          onSelectionChanged: (s) => setState(() => _unit = s.first),
                        ),
                      ],
                    ),
                    if (_unit == 'in')
                      Padding(
                        padding: const EdgeInsets.only(top: Space.sm),
                        child: Text('Convertemos para centímetros ao salvar.', style: t.bodySmall),
                      ),
                    const SizedBox(height: Space.md),
                    for (final m in c.measurements)
                      Padding(
                        padding: const EdgeInsets.only(top: Space.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextField(
                              controller: _c[m.key],
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                              decoration: InputDecoration(labelText: m.label, suffixText: (m.extra['unit'] == 'kg') ? 'kg' : _unit),
                            ),
                            const SizedBox(height: 4),
                            Text(m.extra['how'] ?? '', style: t.bodySmall),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: _saving || cat.value == null ? null : () => _save(cat.value!),
            child: Text(_saving ? 'Salvando…' : 'Salvar medidas'),
          ),
        ),
      ),
    );
  }
}
