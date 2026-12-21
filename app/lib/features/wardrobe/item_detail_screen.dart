import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/components/couture.dart';
import '../../design/components/cutting_table.dart';
import '../../design/tokens.dart';

final _historyProvider = FutureProvider.family<Json, String>((ref, id) => ref.watch(apiProvider).get<Json>('/wardrobe/$id/history'));

class ItemDetailScreen extends ConsumerWidget {
  const ItemDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(itemProvider(id));
    final cat = ref.watch(catalogProvider).value;
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (item.value != null) ...[
            IconButton(
              tooltip: item.value!.favorite ? 'Remover dos favoritos' : 'Favoritar',
              icon: Icon(LucideIcons.heart, color: item.value!.favorite ? AppColors.terraText : null),
              onPressed: () => _patch(context, ref, {'is_favorite': !item.value!.favorite}),
            ),
            IconButton(tooltip: 'Editar', icon: const Icon(LucideIcons.pencil), onPressed: () => context.push('/peca/$id/editar')),
            PopupMenuButton<String>(
              tooltip: 'Mais opções',
              onSelected: (a) => _menu(context, ref, a, item.value!),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'archive', child: Text(item.value!.archived ? 'Desarquivar' : 'Arquivar')),
                if (item.value!.imageUrl != null) const PopupMenuItem(value: 'photo', child: Text('Apagar foto')),
                const PopupMenuItem(value: 'delete', child: Text('Excluir peça')),
              ],
            ),
          ],
        ],
      ),
      body: AsyncView<WardrobeItem>(
        value: item,
        onRetry: () => ref.invalidate(itemProvider(id)),
        data: (it) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, Space.xxxl),
              children: [
                // The piece on its own cutting table, like a card in an archive drawer.
                Semantics(
                  image: true,
                  label: 'Foto de ${it.name}',
                  excludeSemantics: true,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.all(Radii.lg),
                    child: AspectRatio(
                      aspectRatio: 4 / 5,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const TableSurface(),
                          Padding(padding: const EdgeInsets.all(Space.xl), child: TablePiece(it)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: Space.lg),
                Eyebrow(
                  [
                    cat?.label(cat.categories, it.category) ?? it.category,
                    if (it.subcategory != null) it.subcategory!.replaceAll('_', ' '),
                  ].join(', '),
                ),
                const SizedBox(height: Space.sm),
                Semantics(header: true, child: Text(it.name, style: display(32))),
                if (it.archived) ...[const SizedBox(height: Space.sm), const Notice('Peça arquivada: não entra nas sugestões de looks.')],
                const SizedBox(height: Space.lg),
                _LaundryControl(item: it, onChange: (s) => _patch(context, ref, {'laundry_status': s})),
                const SizedBox(height: Space.lg),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _wornToday(context, ref),
                        icon: const Icon(LucideIcons.circleCheck),
                        label: const Text('Usei hoje'),
                      ),
                    ),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.go('/stylist?q=${Uri.encodeQueryComponent('Como usar a peça ${it.name}?')}'),
                        icon: const Icon(LucideIcons.sparkles),
                        label: const Text('Como usar'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.xl),
                _Facts(item: it, catalog: cat),
                const SizedBox(height: Space.xl),
                _History(id: id),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _patch(BuildContext context, WidgetRef ref, Json body) => runAction(context, () async {
    await ref.read(apiProvider).patch('/wardrobe/$id', body);
    ref.invalidate(itemProvider(id));
    invalidateWardrobe(ref);
  });

  Future<void> _wornToday(BuildContext context, WidgetRef ref) => runAction(context, () async {
    await ref.read(apiProvider).post('/wardrobe/$id/mark-worn', {});
    ref.invalidate(itemProvider(id));
    ref.invalidate(_historyProvider(id));
    invalidateWardrobe(ref);
  }, success: 'Registrado. Isso ajuda a variar as próximas sugestões.');

  Future<void> _menu(BuildContext context, WidgetRef ref, String action, WardrobeItem it) async {
    if (action == 'archive') return _patch(context, ref, {'archived': !it.archived});
    final photo = action == 'photo';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(photo ? 'Apagar a foto?' : 'Excluir "${it.name}"?'),
        content: Text(
          photo
              ? 'A foto e a miniatura serão apagadas do servidor. Os dados da peça continuam.'
              : 'A peça, as fotos e o histórico de uso serão apagados. Looks salvos com ela perdem essa peça. Não dá para desfazer.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(c, true),
            child: Text(photo ? 'Apagar foto' : 'Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await runAction(context, () async {
      final api = ref.read(apiProvider);
      if (photo) {
        await api.delete('/wardrobe/$id/photos');
        ref.invalidate(itemProvider(id));
      } else {
        await api.delete('/wardrobe/$id');
        if (context.mounted) leave(context, '/guarda-roupa');
      }
      invalidateWardrobe(ref);
    }, success: photo ? 'Foto apagada.' : 'Peça excluída.');
  }
}

class _LaundryControl extends StatelessWidget {
  const _LaundryControl({required this.item, required this.onChange});
  final WardrobeItem item;
  final ValueChanged<String> onChange;
  @override
  Widget build(BuildContext context) => WordTabs<String>(
    padding: EdgeInsets.zero,
    options: const [('clean', 'Disponível'), ('dirty', 'Para lavar'), ('in_laundry', 'Lavando')],
    selected: item.laundry,
    onSelected: onChange,
  );
}

class _Facts extends StatelessWidget {
  const _Facts({required this.item, required this.catalog});
  final WardrobeItem item;
  final Catalog? catalog;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = catalog;
    String? lab(List<Option>? l, String? k) => k == null || l == null ? k : c!.label(l, k);
    const formal = ['Bem casual', 'Casual', 'Arrumado', 'Social', 'Gala'];
    const warm = ['Bem leve', 'Leve', 'Médio', 'Quente', 'Muito quente'];
    final rows = <(String, Widget)>[
      if (item.colors.isNotEmpty)
        (
          'Cores',
          Wrap(
            spacing: Space.sm,
            runSpacing: 4,
            children: [
              for (final k in item.colors)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ColorDot(c?.color(k)?.hex ?? '#CCCCCC', size: 14),
                    const SizedBox(width: 4),
                    Text(c?.color(k)?.label ?? k, style: t.bodyMedium),
                  ],
                ),
            ],
          ),
        ),
      if (item.pattern != null) ('Estampa', Text(lab(c?.patterns, item.pattern)!, style: t.bodyMedium)),
      if (item.fit != null) ('Caimento', Text(lab(c?.fits, item.fit)!, style: t.bodyMedium)),
      ('Formalidade', Text(formal[item.formality - 1], style: t.bodyMedium)),
      ('Aquece', Text(warm[item.warmth - 1], style: t.bodyMedium)),
      if (item.seasonTags.isNotEmpty) ('Estações', Text(item.seasonTags.map((s) => lab(c?.seasons, s)).join(', '), style: t.bodyMedium)),
      if (item.styleTags.isNotEmpty) ('Estilo', Text(item.styleTags.join(', '), style: t.bodyMedium)),
      if (item.brand != null) ('Marca', Text(item.brand!, style: t.bodyMedium)),
      if (item.sizeLabel != null) ('Tamanho', Text(item.sizeLabel!, style: t.bodyMedium)),
      if (item.notes != null) ('Observações', Text(item.notes!, style: t.bodyMedium)),
    ];
    return Surface(
      child: Column(
        children: [
          for (final (i, (k, v)) in rows.indexed) ...[
            if (i > 0) const Divider(height: Space.xl),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 110, child: Text(k, style: t.bodySmall)),
                Expanded(child: v),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _History extends ConsumerWidget {
  const _History({required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.watch(_historyProvider(id));
    final t = Theme.of(context).textTheme;
    final fmt = DateFormat("d 'de' MMM", 'pt_BR');
    return h.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (d) {
        final dates = List<String>.from(d['worn_on'] ?? []);
        final count = d['wear_count'] as int? ?? dates.length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Uso', style: t.titleSmall),
            const SizedBox(height: Space.sm),
            Text(
              count == 0 ? 'Você ainda não registrou nenhum uso desta peça.' : 'Usada $count vez${count == 1 ? '' : 'es'}.',
              style: t.bodyMedium,
            ),
            if (dates.isNotEmpty) ...[
              const SizedBox(height: Space.sm),
              Wrap(
                spacing: Space.sm,
                runSpacing: Space.sm,
                children: [for (final s in dates.take(12)) Chip(label: Text(fmt.format(DateTime.parse(s))))],
              ),
            ],
          ],
        );
      },
    );
  }
}
