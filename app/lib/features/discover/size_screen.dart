import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/tokens.dart';

final _brandsProvider = FutureProvider<List<Json>>(
  (ref) async => List<Json>.from((await ref.watch(apiProvider).get<List>('/size-charts/brands')).map((e) => Map<String, dynamic>.from(e))),
);

final _chartsProvider = FutureProvider.family<List<Json>, String>(
  (ref, brand) async => List<Json>.from(
    (await ref.watch(apiProvider).get<List>('/size-charts', query: {'brand': brand})).map((e) => Map<String, dynamic>.from(e)),
  ),
);

/// Size assistant. Only answers with a verified chart (with source and date);
/// otherwise says so instead of guessing.
class SizeAssistantScreen extends ConsumerStatefulWidget {
  const SizeAssistantScreen({super.key});
  @override
  ConsumerState<SizeAssistantScreen> createState() => _SizeState();
}

class _SizeState extends ConsumerState<SizeAssistantScreen> {
  String? brand;
  String? chartId;
  String? fit;
  final _product = TextEditingController();
  bool loading = false;
  Json? result;

  @override
  void dispose() {
    _product.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    setState(() => (loading = true, result = null));
    try {
      final r = await ref.read(apiProvider).post<Json>('/sizing/recommend', {
        'size_chart_id': ?chartId,
        'fit_preference': ?fit,
        if (_product.text.trim().isNotEmpty) 'product_reference': _product.text.trim(),
      });
      setState(() => result = r);
    } catch (e) {
      if (mounted) showMessage(context, ApiClient.toApiException(e).message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final brands = ref.watch(_brandsProvider);
    final cat = ref.watch(catalogProvider).value;
    final measurements = ref.watch(measurementsProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Assistente de tamanho')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, Space.md, 20, Space.xxxl),
            children: [
              Text('Qual tamanho pedir?', style: display(32)),
              const SizedBox(height: Space.sm),
              Text(
                'Comparo suas medidas com a tabela oficial da marca — só quando tenho uma tabela verificada, com fonte e data. '
                'Sem tabela, eu não chuto.',
                style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
              ),
              const SizedBox(height: Space.lg),
              Surface(
                onTap: () => context.push('/medidas'),
                child: Row(
                  children: [
                    const Icon(LucideIcons.ruler, color: AppColors.accent),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: Text(
                        measurements.isEmpty
                            ? 'Você ainda não informou suas medidas. Toque para adicionar.'
                            : 'Suas medidas: ${measurements.map((m) => '${m['label']} ${(m['value'] as num).round()} ${m['unit']}').join(', ')}',
                        style: t.bodyMedium,
                      ),
                    ),
                    const Icon(LucideIcons.chevronRight, color: AppColors.inkMuted),
                  ],
                ),
              ),
              const SizedBox(height: Space.xl),
              Text('Marca', style: t.titleSmall),
              const SizedBox(height: Space.sm),
              brands.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(_brandsProvider)),
                data: (list) => list.isEmpty
                    ? const Notice(
                        'Ainda não há tabelas de marcas verificadas. Estamos adicionando apenas tabelas com fonte oficial e permissão de uso. '
                        'Enquanto isso, guarde suas medidas e as referências de tamanho das marcas que você já usa.',
                      )
                    : ChoiceWrap(
                        single: true,
                        options: [for (final b in list) (b['brand'] as String, b['brand'] as String)],
                        selected: {?brand},
                        onChanged: (v) => setState(() => (brand = v.firstOrNull, chartId = null, result = null)),
                      ),
              ),
              if (brand != null) ...[
                const SizedBox(height: Space.xl),
                Text('Tabela', style: t.titleSmall),
                const SizedBox(height: Space.sm),
                ref
                    .watch(_chartsProvider(brand!))
                    .when(
                      loading: () => const LinearProgressIndicator(),
                      error: (e, _) => ErrorView(error: e),
                      data: (charts) => RadioGroup<String>(
                        groupValue: chartId,
                        onChanged: (v) => setState(() => (chartId = v, result = null)),
                        child: Column(
                          children: [
                            for (final c in charts)
                              RadioListTile<String>(
                                contentPadding: EdgeInsets.zero,
                                value: c['id'],
                                title: Text(
                                  [
                                    cat?.label(cat.categories, c['category']) ?? c['category'],
                                    if (c['line'] != null) c['line'],
                                  ].join(', '),
                                ),
                                subtitle: Text(
                                  '${c['measurement_basis'] == 'body' ? 'Medidas do corpo' : 'Medidas da peça'}, conferida em ${c['checked_at']}'
                                  '${c['status'] == 'demo' ? '. Tabela de demonstração' : ''}',
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
              ],
              const SizedBox(height: Space.xl),
              Text('Caimento desejado', style: t.titleSmall),
              const SizedBox(height: Space.sm),
              if (cat != null)
                ChoiceWrap(
                  single: true,
                  options: [for (final f in cat.fits) (f.key, f.label)],
                  selected: {?fit},
                  onChanged: (v) => setState(() => fit = v.firstOrNull),
                ),
              const SizedBox(height: Space.lg),
              TextField(
                controller: _product,
                maxLength: 500,
                decoration: const InputDecoration(labelText: 'Link ou nome do produto (opcional)', hintText: 'Para você lembrar depois'),
              ),
              const SizedBox(height: Space.md),
              FilledButton(
                onPressed: chartId == null || loading ? null : _ask,
                child: Text(loading ? 'Comparando…' : 'Ver tamanho sugerido'),
              ),
              if (result != null) ...[const SizedBox(height: Space.xl), _SizeResult(r: result!)],
            ],
          ),
        ),
      ),
    );
  }
}

class _SizeResult extends StatelessWidget {
  const _SizeResult({required this.r});
  final Json r;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final status = r['status'] as String;
    if (status == 'sem_tabela' || status == 'escolha_a_linha') return Notice(r['message'] ?? '', kind: NoticeKind.warning);
    final per = List<Json>.from((r['per_measurement'] ?? []).map((e) => Map<String, dynamic>.from(e)));
    final reasons = List<String>.from(r['reasons'] ?? []);
    final caveats = List<String>.from(r['caveats'] ?? []);
    final missing = List<String>.from(r['missing_measurements'] ?? []);
    final chart = Map<String, dynamic>.from(r['chart'] ?? {});
    final headline = switch (status) {
      'recomendado' => 'Tamanho sugerido',
      'entre_tamanhos' => 'Entre dois tamanhos',
      'fora_da_tabela' => 'Fora da tabela desta marca',
      'faltam_medidas' => 'Faltam medidas',
      _ => 'Resultado',
    };
    return Surface(
      padding: const EdgeInsets.all(Space.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [Eyebrow(headline), const Spacer(), if (r['confidence'] != null) ConfidenceBadge(r['confidence'])]),
          const SizedBox(height: Space.sm),
          if (r['suggested_size'] != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(r['suggested_size'], style: display(56, color: AppColors.inkStrong)),
                if (r['alternative_size'] != null) ...[
                  const SizedBox(width: Space.md),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text('ou ${r['alternative_size']}', style: t.titleMedium),
                  ),
                ],
              ],
            ),
          if (missing.isNotEmpty) ...[
            const SizedBox(height: Space.sm),
            Notice('Para esta tabela preciso de: ${missing.join(', ')}.', kind: NoticeKind.warning),
            const SizedBox(height: Space.sm),
            OutlinedButton(onPressed: () => context.push('/medidas'), child: const Text('Adicionar medidas')),
          ],
          if (status == 'fora_da_tabela') ...[
            const SizedBox(height: Space.sm),
            const Notice('Suas medidas ficam fora dos tamanhos que esta marca publica. Isso diz respeito à tabela da marca, não a você.'),
          ],
          if (per.isNotEmpty) ...[
            const SizedBox(height: Space.lg),
            for (final p in per)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    SizedBox(width: 90, child: Text('${p['measurement']}', style: t.bodySmall)),
                    Text('${(p['value_cm'] as num).round()} cm', style: t.bodyMedium),
                    const Spacer(),
                    Text(p['size'] ?? (p['beyond'] == 'acima' ? 'acima da tabela' : 'abaixo da tabela'), style: t.titleSmall),
                  ],
                ),
              ),
          ],
          for (final s in reasons)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('• $s', style: t.bodyMedium),
            ),
          const SizedBox(height: Space.md),
          for (final s in caveats)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(s, style: t.bodySmall),
            ),
          const Divider(height: Space.xl),
          Text(
            'Fonte: tabela ${chart['brand']}, ${chart['source_type']}, conferida em ${chart['checked_at']}'
            '${chart['status'] == 'demo' ? '. Tabela fictícia de demonstração' : ''}',
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }
}
