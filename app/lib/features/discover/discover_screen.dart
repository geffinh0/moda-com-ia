import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/tokens.dart';

class DiscoverScreen extends ConsumerWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final insights = ref.watch(insightsProvider);
    final color = ref.watch(latestColorProvider).value;
    final saved = ref.watch(savedOutfitsProvider).value;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(insightsProvider);
            ref.invalidate(savedOutfitsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, Space.xxxl),
            children: [
              const Eyebrow('Para você'),
              const SizedBox(height: Space.sm),
              Semantics(header: true, child: Text('Descobrir', style: display(36))),
              const SizedBox(height: Space.xl),
              Row(
                children: [
                  Expanded(
                    child: _Tool(
                      icon: LucideIcons.palette,
                      title: 'Coloração',
                      subtitle: color == null ? 'Descubra sua paleta' : (color['result_label'] as String).split('·').first.trim(),
                      onTap: () => context.push('/cores'),
                    ),
                  ),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: _Tool(
                      icon: LucideIcons.ruler,
                      title: 'Tamanhos',
                      subtitle: 'Qual tamanho pedir',
                      onTap: () => context.push('/tamanhos'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.xxl),
              insights.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(insightsProvider)),
                data: (d) => _Insights(d: d),
              ),
              if (saved != null && saved.isNotEmpty) ...[
                const SizedBox(height: Space.xxl),
                SectionHeader('Looks salvos', eyebrow: '${saved.length}'),
                const SizedBox(height: Space.md),
                for (final o in saved.take(5))
                  Padding(
                    padding: const EdgeInsets.only(bottom: Space.sm),
                    child: Surface(
                      padding: const EdgeInsets.all(Space.md),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.bookmarkCheck, color: AppColors.forest),
                          const SizedBox(width: Space.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(o.pieces.where((p) => p.role != 'bag').map((p) => p.item.name).join(' + '), style: t.bodyMedium),
                                if (o.occasionLabel != null) Text(o.occasionLabel!, style: t.bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Surface(
    onTap: onTap,
    color: AppColors.sageTint,
    child: SizedBox(
      height: 112,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.deepForest),
          const Spacer(),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    ),
  );
}

class _Insights extends StatelessWidget {
  const _Insights({required this.d});
  final Json d;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final total = d['total_items'] as int;
    final combos = d['approx_combinations'] as int? ?? 0;
    final gaps = List<Json>.from((d['gaps'] ?? []).map((e) => Map<String, dynamic>.from(e)));
    final under = List<Json>.from((d['underused'] ?? []).map((e) => Map<String, dynamic>.from(e)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Seu guarda-roupa', eyebrow: 'Raio-x'),
        const SizedBox(height: Space.md),
        Row(
          children: [
            Expanded(
              child: _Stat(value: '$total', label: 'peças'),
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: _Stat(value: combos > 999 ? '999+' : '$combos', label: 'combinações possíveis (aprox.)'),
            ),
          ],
        ),
        if (under.isNotEmpty) ...[
          const SizedBox(height: Space.xl),
          Text('Paradas há mais de 60 dias — que tal dar uma chance?', style: t.titleSmall),
          const SizedBox(height: Space.sm),
          for (final u in under.take(4))
            ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 52,
              leading: const Icon(LucideIcons.hourglass, size: 20, color: AppColors.clayDeep),
              title: Text(u['name']),
              subtitle: Text(
                u['wear_count'] == 0
                    ? 'Nunca registrada como usada'
                    : 'Usada ${u['wear_count']}x · última vez em ${_date(u['last_worn_at'])}',
              ),
              trailing: const Icon(LucideIcons.chevronRight, size: 18),
              onTap: () => context.push('/peca/${u['id']}'),
            ),
        ],
        if (gaps.isNotEmpty) ...[
          const SizedBox(height: Space.xl),
          Text('O que ampliaria suas combinações', style: t.titleSmall),
          const SizedBox(height: Space.sm),
          for (final g in gaps)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.sm),
              child: Surface(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(LucideIcons.plus, size: 20, color: AppColors.forest),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(g['title'], style: t.titleSmall),
                          const SizedBox(height: 2),
                          Text(g['why'], style: t.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Text(d['note'] ?? '', style: t.bodySmall),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value, label;
  @override
  Widget build(BuildContext context) => Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: display(40, color: AppColors.deepForest)),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}

String _date(String? iso) => iso == null ? '—' : DateFormat("d 'de' MMM", 'pt_BR').format(DateTime.parse(iso));
