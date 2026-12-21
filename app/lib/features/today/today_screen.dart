import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/components/couture.dart';
import '../../design/components/cutting_table.dart';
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
  int _dir = 1;

  @override
  void initState() {
    super.initState();
    final occ = ref.read(styleProfileProvider).value?['common_occasions'];
    if (occ is List && occ.isNotEmpty) occasion = occ.first;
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
      setState(() => (result = r, _page = 0, _dir = 1));
    } catch (e) {
      setState(() => error = ApiClient.toApiException(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _goto(int i, int count) {
    if (i < 0 || i >= count) return;
    setState(() => (_dir = i > _page ? 1 : -1, _page = i));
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
    final month = DateFormat('MMMM', 'pt_BR').format(now);
    final weekday = DateFormat('EEEE', 'pt_BR').format(now);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.accent,
          backgroundColor: AppColors.surface,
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
                    Text(
                      '${toBeginningOfSentenceCase(weekday)}, ${now.day} de $month',
                      style: ui(14, weight: FontWeight.w600, color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: Space.sm),
                    Semantics(
                      header: true,
                      child: Text(name == null ? 'O que vestir hoje?' : '$greeting, $name.\nO que vestir hoje?', style: display(34, height: 1.1)),
                    ),
                    const SizedBox(height: Space.md),
                    const _WeatherLine(),
                    const SizedBox(height: Space.xl),
                    Text('Para onde você vai?', style: t.titleSmall),
                  ],
                ),
              ),
              if (cat != null)
                WordTabs<String>(
                  options: [for (final o in cat.occasions) (o.key, o.label)],
                  selected: occasion,
                  onSelected: (k) => setState(() => occasion = k),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, Space.md, 20, Space.xl),
                child: FilledButton(
                  onPressed: loading ? null : () => _generate(),
                  child: loading
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onAccent))
                      : Text(result == null ? 'Montar looks' : 'Montar de novo'),
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, Space.lg),
                  child: Notice(error!.message, kind: NoticeKind.error),
                ),
              if (result != null)
                ..._results(context, result!, now, month)
              else
                Padding(
                  padding: Space.screen,
                  child: _EmptyTable(
                    date: now,
                    month: month,
                    starting: total != null && total < 3,
                    onAdd: () => context.push('/peca/nova'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _results(BuildContext context, Json r, DateTime now, String month) {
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
    final page = _page.clamp(0, outfits.length - 1);
    final o = outfits[page];
    final numeral = DateNumeral(now, month: month);
    return [
      Padding(
        padding: Space.screen,
        child: Row(
          children: [
            Expanded(
              child: Text(
                outfits.length == 1 ? 'Um look para hoje' : '${outfits.length} looks para hoje',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (outfits.length > 1) ...[
              TextButton(onPressed: page > 0 ? () => _goto(page - 1, outfits.length) : null, child: const Text('Anterior')),
              Text('${page + 1} de ${outfits.length}', style: ui(13, color: AppColors.inkMuted, tabular: true)),
              TextButton(
                onPressed: page < outfits.length - 1 ? () => _goto(page + 1, outfits.length) : null,
                child: const Text('Próximo'),
              ),
            ],
          ],
        ),
      ),
      if (excludedText.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, Space.sm),
          child: Text('Ficaram de fora: $excludedText.', style: Theme.of(context).textTheme.bodySmall),
        ),
      const SizedBox(height: Space.sm),
      LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 900) {
            return Padding(
              padding: Space.screen,
              child: Wrap(
                spacing: Space.xl,
                runSpacing: Space.xl,
                children: [
                  for (final x in outfits) SizedBox(width: (c.maxWidth - 40 - Space.xl * 2) / 3, child: _card(x, compact: true)),
                ],
              ),
            );
          }
          // One look on the table at a time; swipe the table or use Anterior/Próximo.
          return GestureDetector(
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() < 250) return;
              _goto(page + (v < 0 ? 1 : -1), outfits.length);
            },
            child: Padding(
              padding: Space.screen,
              child: AnimatedSwitcher(
                duration: Motion.of(context, Motion.stage),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) {
                  final incoming = child.key == ValueKey(o.id);
                  final dx = (incoming ? 0.18 : -0.18) * _dir;
                  return FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween(begin: Offset(dx, 0), end: Offset.zero).animate(anim),
                      child: child,
                    ),
                  );
                },
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous.map((w) => Positioned(left: 0, right: 0, top: 0, child: w)), ?current],
                ),
                child: KeyedSubtree(key: ValueKey(o.id), child: _card(o, overlay: numeral)),
              ),
            ),
          );
        },
      ),
    ];
  }

  Widget _card(Outfit o, {bool compact = false, Widget? overlay}) => LiveOutfitCard(
    key: ValueKey(o.id),
    outfit: o,
    compact: compact,
    overlay: overlay,
    onRegenerate: loading ? null : () => _generate(more: true),
    onPieceTap: (p) => context.push('/peca/${p.item.id}'),
  );
}

/// Before the first look: the empty table, the date on it, and one sentence.
class _EmptyTable extends StatelessWidget {
  const _EmptyTable({required this.date, required this.month, required this.starting, required this.onAdd});
  final DateTime date;
  final String month;
  final bool starting;
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: const BorderRadius.all(Radii.lg),
        child: AspectRatio(
          aspectRatio: 5 / 4,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const TableSurface(),
              DateNumeral(date, month: month, alignment: const Alignment(-0.7, 0)),
            ],
          ),
        ),
      ),
      const SizedBox(height: Space.lg),
      if (starting) ...[
        Text('Seu guarda-roupa ainda está começando', style: display(22)),
        const SizedBox(height: Space.sm),
        Text(
          'Com uma parte de cima, uma de baixo e um calçado eu já consigo montar um look.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: Space.sm),
        OutlinedButton(onPressed: onAdd, child: const Text('Adicionar peça')),
      ] else
        Text(
          'Eu combino só peças do seu guarda-roupa, pela ocasião, o clima, as cores, o seu estilo e o que você tem usado pouco. '
          'Cada look vem com o porquê, e você pode trocar qualquer peça.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
    ],
  );
}

/// The weather as one sentence, with the source credited (CC BY 4.0).
class _WeatherLine extends ConsumerWidget {
  const _WeatherLine();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(weatherProvider);
    final t = Theme.of(context).textTheme;
    return w.when(
      loading: () => const SizedBox(height: 44),
      error: (_, _) => Text('Clima indisponível agora; os looks não serão ajustados à temperatura.', style: t.bodyMedium),
      data: (r) {
        if (r['status'] != 'ok') {
          final fix = r['status'] == 'no_location';
          return Row(
            children: [
              Expanded(child: Text(r['message'] ?? 'Sem clima.', style: t.bodyMedium)),
              if (fix) TextButton(onPressed: () => context.push('/estilo'), child: const Text('Informar cidade')),
            ],
          );
        }
        final info = WeatherInfo(Map<String, dynamic>.from(r['weather']));
        final range = info.min != null && info.max != null ? ' Mínima de ${info.min!.round()}°, máxima de ${info.max!.round()}°.' : '';
        final rain = info.rainChance != null ? ' Chance de chuva de ${info.rainChance}%.' : '';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${info.temp.round()}°', style: display(22, color: AppColors.accent)),
                  TextSpan(text: ' em ${info.location}, ${info.conditionLabel.toLowerCase()}.$range$rain'),
                ],
              ),
              style: ui(15, color: AppColors.ink, height: 1.45),
            ),
            const SizedBox(height: 2),
            Text(info.attribution, style: ui(12, color: AppColors.inkMuted)),
          ],
        );
      },
    );
  }
}
