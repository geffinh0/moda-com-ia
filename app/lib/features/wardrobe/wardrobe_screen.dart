import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/components/garment.dart';
import '../../design/tokens.dart';

class WardrobeScreen extends ConsumerStatefulWidget {
  const WardrobeScreen({super.key});
  @override
  ConsumerState<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends ConsumerState<WardrobeScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(wardrobeQueryProvider).q;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _setQuery(WardrobeQuery q) => ref.read(wardrobeQueryProvider.notifier).set(q);

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _setQuery(ref.read(wardrobeQueryProvider).copy(q: v.trim())));
  }

  void _addSheet() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            minTileHeight: 64,
            leading: const Icon(LucideIcons.camera),
            title: const Text('Com foto'),
            subtitle: const Text('Sugiro cores e estampa; você confirma tudo.'),
            onTap: () {
              Navigator.pop(c);
              context.push('/peca/nova?foto=1');
            },
          ),
          ListTile(
            minTileHeight: 64,
            leading: const Icon(LucideIcons.pencilLine),
            title: const Text('Sem foto'),
            subtitle: const Text('Só nome, tipo e cor — leva 20 segundos.'),
            onTap: () {
              Navigator.pop(c);
              context.push('/peca/nova');
            },
          ),
          const SizedBox(height: Space.md),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final q = ref.watch(wardrobeQueryProvider);
    final page = ref.watch(wardrobeProvider);
    final cat = ref.watch(catalogProvider).value;
    final t = Theme.of(context).textTheme;
    final counts = Map<String, dynamic>.from(page.value?['counts_by_category'] ?? {});
    final totalAll = counts.values.fold<int>(0, (a, b) => a + (b as int));

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addSheet,
        icon: const Icon(LucideIcons.plus),
        label: const Text('Adicionar peça'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => invalidateWardrobe(ref),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, Space.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Eyebrow(totalAll == 0 ? 'Seu acervo' : '$totalAll peça${totalAll == 1 ? '' : 's'}'),
                      const SizedBox(height: Space.sm),
                      Semantics(header: true, child: Text('Guarda-roupa', style: display(36))),
                      const SizedBox(height: Space.lg),
                      TextField(
                        controller: _search,
                        onChanged: _onSearch,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Buscar por nome, marca ou observação',
                          prefixIcon: const Icon(LucideIcons.search, size: 20),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Limpar busca',
                                  icon: const Icon(LucideIcons.x, size: 18),
                                  onPressed: () {
                                    _search.clear();
                                    _setQuery(q.copy(q: ''));
                                  },
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (cat != null)
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: Space.screen,
                      children: [
                        _chip('Todas', q.category == null, () => _setQuery(q.copy(clearCategory: true))),
                        for (final c in cat.categories)
                          _chip(
                            '${c.label}${counts[c.key] != null ? ' · ${counts[c.key]}' : ''}',
                            q.category == c.key,
                            () => _setQuery(q.category == c.key ? q.copy(clearCategory: true) : q.copy(category: c.key)),
                          ),
                      ],
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, Space.sm, 12, Space.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.only(left: 20),
                          child: Row(
                            spacing: Space.sm,
                            children: [
                              for (final (k, l, i) in const [
                                ('favoritos', 'Favoritas', LucideIcons.heart),
                                ('lavar', 'Para lavar', LucideIcons.washingMachine),
                                ('parados', 'Paradas há 60 dias', LucideIcons.hourglass),
                                ('arquivadas', 'Arquivadas', LucideIcons.archive),
                              ])
                                FilterChip(
                                  avatar: Icon(i, size: 16),
                                  label: Text(l),
                                  selected: q.filter == k,
                                  onSelected: (v) => _setQuery(v ? q.copy(filter: k) : q.copy(clearFilter: true)),
                                ),
                            ],
                          ),
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Ordenar',
                        icon: const Icon(LucideIcons.arrowUpDown),
                        initialValue: q.sort,
                        onSelected: (s) => _setQuery(q.copy(sort: s)),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'recent', child: Text('Mais recentes')),
                          PopupMenuItem(value: 'name', child: Text('Nome (A–Z)')),
                          PopupMenuItem(value: 'most_worn', child: Text('Mais usadas')),
                          PopupMenuItem(value: 'least_worn', child: Text('Menos usadas')),
                          PopupMenuItem(value: 'last_worn', child: Text('Usadas há mais tempo')),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              ...page.when(
                loading: () => [const SliverFillRemaining(hasScrollBody: false, child: LoadingView())],
                error: (e, _) => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: ErrorView(error: e, onRetry: () => invalidateWardrobe(ref)),
                  ),
                ],
                data: (p) {
                  final items = (p['items'] as List).map((e) => WardrobeItem(Map<String, dynamic>.from(e))).toList();
                  if (items.isEmpty) {
                    final filtered = q.q.isNotEmpty || q.category != null || q.filter != null;
                    return [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: filtered
                            ? EmptyState(
                                icon: LucideIcons.searchX,
                                title: 'Nada encontrado',
                                message: 'Nenhuma peça corresponde a esses filtros.',
                                action: 'Limpar filtros',
                                onAction: () {
                                  _search.clear();
                                  _setQuery(const WardrobeQuery());
                                },
                              )
                            : EmptyState(
                                icon: LucideIcons.shirt,
                                title: 'Comece pelo básico',
                                message: 'Adicione 2 partes de cima, 2 de baixo e 1 calçado. Com isso eu já monto o primeiro look.',
                                action: 'Adicionar peça',
                                onAction: _addSheet,
                              ),
                      ),
                    ];
                  }
                  final total = p['total'] as int;
                  return [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                      sliver: SliverGrid(
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 200,
                          mainAxisSpacing: Space.lg,
                          crossAxisSpacing: Space.md,
                          childAspectRatio: 0.68,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (_, i) => GarmentCard(items[i], onTap: () => context.push('/peca/${items[i].id}')),
                          childCount: items.length,
                        ),
                      ),
                    ),
                    if (total > items.length)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(Space.lg),
                          child: Text(
                            'Mostrando ${items.length} de $total. Use a busca ou os filtros para encontrar o resto.',
                            style: t.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 96)),
                  ];
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: Space.sm),
    child: ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => onTap()),
  );
}
