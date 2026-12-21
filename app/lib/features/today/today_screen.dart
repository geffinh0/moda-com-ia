import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/tokens.dart';
import 'outfit_actions.dart';

final weatherProvider = FutureProvider<Json>((ref) {
  ref.watch(sessionProvider.select((s) => s?['city_code']));
  return ref.watch(apiProvider).get<Json>('/weather');
});

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});
  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  String occasion = 'casual';
  bool loading = false;
  Json? result;
  ApiException? error;
  final List<String> _seen = [];
  int _page = 0;
  final _pager = PageController(viewportFraction: 0.94);

  @override
  void initState() {
    super.initState();
    final occ = ref.read(styleProfileProvider).value?['common_occasions'];
    if (occ is List && occ.isNotEmpty) occasion = occ.first;
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _generate({bool more = false}) async {
    setState(() => (loading = true, error = null));
    if (!more) _seen.clear();
    try {
      final r = await ref.read(apiProvider).post<Json>('/outfits/recommend', {
        'occasion': occasion,
        'limit': 3,
        'exclude_outfit_ids': _seen.take(20).toList(),
      });
      for (final o in r['outfits'] as List) {
        _seen.add(o['id']);
      }
      setState(() => (result = r, _page = 0));
      if (_pager.hasClients) _pager.jumpToPage(0);
    } catch (e) {
      setState(() => error = ApiClient.toApiException(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    final cat = ref.watch(catalogProvider).value;
    final insights = ref.watch(insightsProvider).value;
    final t = Theme.of(context).textTheme;
    final name = (me?['display_name'] as String?)?.split(' ').first;
    final now = DateTime.now();
    final greeting = now.hour < 12 ? 'Bom dia' : (now.hour < 18 ? 'Boa tarde' : 'Boa noite');
    final total = insights?['total_items'] as int?;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(weatherProvider);
            ref.invalidate(insightsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: Space.xxxl),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eyebrow(toBeginningOfSentenceCase(DateFormat("EEEE, d 'de' MMMM", 'pt_BR').format(now))),
                    const SizedBox(height: Space.sm),
                    Semantics(
                      header: true,
                      child: Text(name == null ? 'O que vestir hoje?' : '$greeting, $name.\nO que vestir hoje?', style: display(36)),
                    ),
                    const SizedBox(height: Space.lg),
                    const _WeatherStrip(),
                    const SizedBox(height: Space.xl),
                    Text('Para qual ocasião?', style: t.titleSmall),
                    const SizedBox(height: Space.sm),
                  ],
                ),
              ),
              if (cat != null)
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: Space.screen,
                    children: [
                      for (final o in cat.occasions)
                        Padding(
                          padding: const EdgeInsets.only(right: Space.sm),
                          child: ChoiceChip(
                            label: Text(o.label),
                            selected: occasion == o.key,
                            onSelected: (_) => setState(() => occasion = o.key),
                          ),
                        ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, Space.lg, 20, Space.xl),
                child: FilledButton.icon(
                  onPressed: loading ? null : () => _generate(),
                  icon: loading
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.paper))
                      : const Icon(LucideIcons.sparkles),
                  label: Text(result == null ? 'Montar looks' : 'Montar de novo'),
                ),
              ),
              if (error != null)
                Padding(
                  padding: Space.screen,
                  child: Notice(error!.message, kind: NoticeKind.error),
                ),
              if (result == null && total != null && total < 3)
                Padding(
                  padding: Space.screen,
                  child: EmptyState(
                    icon: LucideIcons.shirt,
                    title: 'Seu guarda-roupa ainda está começando',
                    message: 'Com uma parte de cima, uma de baixo e um calçado eu já consigo montar um look.',
                    action: 'Adicionar peça',
                    onAction: () => context.push('/peca/nova'),
                  ),
                ),
              if (result != null) ..._results(context, result!),
              if (result == null && (total ?? 0) >= 3) const _Tips(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _results(BuildContext context, Json r) {
    final outfits = (r['outfits'] as List).map((o) => Outfit(Map<String, dynamic>.from(o))).toList();
    final msg = r['message'] as String?;
    if (outfits.isEmpty) {
      return [
        Padding(
          padding: Space.screen,
          child: EmptyState(
            icon: LucideIcons.layers,
            title: 'Não deu para montar um look',
            message: msg ?? 'Faltam peças disponíveis.',
            action: 'Adicionar peça',
            onAction: () => context.push('/peca/nova'),
            secondary: TextButton(onPressed: () => context.go('/guarda-roupa'), child: const Text('Ver guarda-roupa')),
          ),
        ),
      ];
    }
    final excluded = Map<String, dynamic>.from(r['excluded_counts'] ?? {})..remove('arquivadas');
    final excludedText = excluded.entries.where((e) => (e.value as int) > 0).map((e) => '${e.value} por ${e.key}').join(', ');
    return [
      Padding(
        padding: Space.screen,
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${outfits.length} sugest${outfits.length == 1 ? 'ão' : 'ões'} para você',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Text('${_page + 1} de ${outfits.length}', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
      if (excludedText.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, Space.sm, 20, 0),
          child: Text('Ficaram de fora: $excludedText.', style: Theme.of(context).textTheme.bodySmall),
        ),
      const SizedBox(height: Space.md),
      // Pages size themselves to the tallest reasonable card; on wide screens show a centered column instead.
      LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 900) {
            return Padding(
              padding: Space.screen,
              child: Wrap(
                spacing: Space.lg,
                runSpacing: Space.lg,
                children: [for (final o in outfits) SizedBox(width: (c.maxWidth - 40 - Space.lg * 2) / 3, child: _card(o, compact: true))],
              ),
            );
          }
          return SizedBox(
            height: 760,
            child: PageView(
              controller: _pager,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                for (final o in outfits)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: SingleChildScrollView(child: _card(o)),
                  ),
              ],
            ),
          );
        },
      ),
    ];
  }

  Widget _card(Outfit o, {bool compact = false}) => LiveOutfitCard(
    key: ValueKey(o.id),
    outfit: o,
    compact: compact,
    onRegenerate: loading ? null : () => _generate(more: true),
    onPieceTap: (p) => context.push('/peca/${p.item.id}'),
  );
}

class _WeatherStrip extends ConsumerWidget {
  const _WeatherStrip();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(weatherProvider);
    final t = Theme.of(context).textTheme;
    return w.when(
      loading: () => const SizedBox(height: 56),
      error: (_, _) => const Notice('Clima indisponível agora; os looks não serão ajustados à temperatura.'),
      data: (r) {
        if (r['status'] != 'ok') {
          return Surface(
            onTap: r['status'] == 'no_location' ? () => context.push('/estilo') : null,
            child: Row(
              children: [
                const Icon(LucideIcons.cloudOff, color: AppColors.muted),
                const SizedBox(width: Space.md),
                Expanded(child: Text(r['message'] ?? 'Sem clima.', style: t.bodyMedium)),
              ],
            ),
          );
        }
        final info = WeatherInfo(Map<String, dynamic>.from(r['weather']));
        final icon = switch (info.condition) {
          'chuva' || 'chuva_fraca' => LucideIcons.cloudRain,
          'tempestade' => LucideIcons.cloudLightning,
          'nublado' => LucideIcons.cloud,
          'parcialmente_nublado' => LucideIcons.cloudSun,
          'neblina' => LucideIcons.cloudFog,
          'neve' => LucideIcons.snowflake,
          _ => LucideIcons.sun,
        };
        return Semantics(
          label: 'Clima em ${info.location}: ${info.temp.round()} graus, ${info.conditionLabel}',
          excludeSemantics: true,
          child: Surface(
            color: AppColors.sageTint,
            child: Row(
              children: [
                Icon(icon, color: AppColors.forest, size: 28),
                const SizedBox(width: Space.md),
                Text('${info.temp.round()}°', style: display(32, color: AppColors.deepForest)),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(info.conditionLabel, style: t.titleSmall),
                      Text(
                        [
                          info.location,
                          if (info.min != null && info.max != null) 'mín ${info.min!.round()}° · máx ${info.max!.round()}°',
                          if (info.rainChance != null) 'chuva ${info.rainChance}%',
                        ].join(' · '),
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
                Tooltip(
                  message: info.attribution,
                  child: const Icon(LucideIcons.info, size: 16, color: AppColors.muted),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Tips extends StatelessWidget {
  const _Tips();
  @override
  Widget build(BuildContext context) => Padding(
    padding: Space.screen,
    child: Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Como funciona'),
          const SizedBox(height: Space.sm),
          Text(
            'Eu combino só peças do seu guarda-roupa, levando em conta a ocasião, o clima, as cores, o seu estilo e o que você '
            'tem usado pouco. Cada look vem com o porquê — e você pode trocar qualquer peça.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    ),
  );
}
