import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/tokens.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.editing = false});
  final bool editing;
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingState();
}

class _OnboardingState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  bool _loaded = false, _saving = false;
  Set<String> goals = {}, occasions = {}, liked = {}, disliked = {}, fits = {}, comfort = {}, colors = {}, avoided = {};
  String? city;
  final _lifestyle = TextEditingController();
  final _references = TextEditingController();
  final _fitNotes = TextEditingController();

  static const _steps = ['Objetivos', 'Rotina', 'Estilo', 'Caimento', 'Cores', 'Clima'];

  void _load(Json sp, Json? me) {
    if (_loaded) return;
    _loaded = true;
    Set<String> s(String k) => Set<String>.from(sp[k] ?? []);
    goals = s('style_goals');
    occasions = s('common_occasions');
    liked = s('preferred_style_tags');
    disliked = s('disliked_style_tags');
    fits = s('preferred_fit');
    comfort = s('comfort_requirements');
    colors = s('preferred_colors');
    avoided = s('avoided_colors');
    _lifestyle.text = sp['lifestyle_context'] ?? '';
    _references.text = sp['style_references'] ?? '';
    _fitNotes.text = sp['fit_notes'] ?? '';
    city = me?['city_code'];
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    final api = ref.read(apiProvider);
    await runAction(context, () async {
      await api.put('/me/style-profile', {
        'style_goals': goals.toList(),
        'common_occasions': occasions.toList(),
        'preferred_style_tags': liked.toList(),
        'disliked_style_tags': disliked.toList(),
        'preferred_fit': fits.toList(),
        'comfort_requirements': comfort.toList(),
        'preferred_colors': colors.toList(),
        'avoided_colors': avoided.toList(),
        'lifestyle_context': _lifestyle.text.trim().isEmpty ? null : _lifestyle.text.trim(),
        'style_references': _references.text.trim().isEmpty ? null : _references.text.trim(),
        'fit_notes': _fitNotes.text.trim().isEmpty ? null : _fitNotes.text.trim(),
        'mark_onboarding_complete': true,
      });
      if (city != null) await api.patch('/me/profile', {'city_code': city});
      ref.invalidate(styleProfileProvider);
      await ref.read(sessionProvider.notifier).refreshMe();
      if (!mounted) return;
      if (widget.editing) {
        showMessage(context, 'Perfil de estilo atualizado.');
        leave(context, '/perfil');
      } else {
        setState(() => _step = _steps.length); // completion page
      }
    });
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final cat = ref.watch(catalogProvider);
    final sp = ref.watch(styleProfileProvider);
    final me = ref.watch(sessionProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editing ? 'Seu estilo' : ''),
        leading: widget.editing
            ? const BackButton()
            : (_step > 0 && _step < _steps.length ? BackButton(onPressed: () => setState(() => _step--)) : null),
        actions: [
          if (!widget.editing && _step < _steps.length)
            TextButton(onPressed: _saving ? null : _finish, child: const Text('Pular por agora')),
        ],
      ),
      body: AsyncView<Catalog>(
        value: cat,
        onRetry: () => ref.invalidate(catalogProvider),
        data: (c) => AsyncView<Json>(
          value: sp,
          onRetry: () => ref.invalidate(styleProfileProvider),
          data: (profile) {
            _load(profile, me);
            if (_step >= _steps.length) {
              return _Done(
                onAdd: () => context
                  ..go('/guarda-roupa')
                  ..push('/peca/nova'),
                onLater: () => context.go('/hoje'),
              );
            }
            return Column(
              children: [
                Padding(
                  padding: Space.screen,
                  child: Semantics(
                    label: 'Etapa ${_step + 1} de ${_steps.length}: ${_steps[_step]}',
                    child: Row(
                      children: [
                        for (var i = 0; i < _steps.length; i++)
                          Expanded(
                            child: AnimatedContainer(
                              duration: Motion.of(context, Motion.base),
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              height: 4,
                              decoration: BoxDecoration(
                                color: i <= _step ? AppColors.accent : AppColors.line,
                                borderRadius: const BorderRadius.all(Radii.pill),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 24), children: _page(c)),
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _saving ? null : () => _step == _steps.length - 1 ? _finish() : setState(() => _step++),
                            child: Text(_step == _steps.length - 1 ? (widget.editing ? 'Salvar' : 'Concluir') : 'Continuar'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _title(String eyebrow, String title, String sub) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Eyebrow(eyebrow),
      const SizedBox(height: Space.sm),
      Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.displaySmall)),
      const SizedBox(height: Space.sm),
      Text(sub, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted)),
      const SizedBox(height: Space.xl),
    ],
  );

  Widget _label(String s) => Padding(
    padding: const EdgeInsets.only(top: Space.lg, bottom: Space.sm),
    child: Text(s, style: Theme.of(context).textTheme.titleSmall),
  );

  List<Widget> _page(Catalog c) {
    List<(String, String)> plain(List<String> l) => [for (final s in l) (s, s[0].toUpperCase() + s.substring(1))];
    switch (_step) {
      case 0:
        return [
          _title('1 · Objetivos', 'O que você quer do seu stylist?', 'Escolha quantos quiser. Isso orienta as sugestões, não limita.'),
          ChoiceWrap(options: plain(c.styleGoals), selected: goals, onChanged: (v) => setState(() => goals = v)),
        ];
      case 1:
        return [
          _title('2 · Rotina', 'Para quais ocasiões você se veste com frequência?', 'Usamos isso para priorizar looks e apontar lacunas.'),
          ChoiceWrap(
            options: [for (final o in c.occasions) (o.key, o.label)],
            selected: occasions,
            onChanged: (v) => setState(() => occasions = v),
          ),
          _label('Conte um pouco da sua rotina (opcional)'),
          TextField(
            controller: _lifestyle,
            maxLength: 500,
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'Ex.: trabalho híbrido, vou de transporte público, calor na maior parte do ano.'),
          ),
        ];
      case 2:
        return [
          _title('3 · Estilo', 'Quais estilos têm a sua cara?', 'Marque os que você gosta. Na segunda lista, os que prefere evitar.'),
          ChoiceWrap(
            options: plain(c.styleTags),
            selected: liked,
            onChanged: (v) => setState(() => (liked = v, disliked = disliked.difference(v))),
          ),
          _label('Prefiro evitar'),
          ChoiceWrap(
            options: plain(c.styleTags),
            selected: disliked,
            onChanged: (v) => setState(() => (disliked = v, liked = liked.difference(v))),
          ),
          _label('Referências de estilo (opcional)'),
          TextField(
            controller: _references,
            maxLength: 500,
            decoration: const InputDecoration(hintText: 'Pessoas, filmes, lugares que te inspiram'),
          ),
        ];
      case 3:
        return [
          _title(
            '4 · Caimento e conforto',
            'Como você gosta que a roupa vista?',
            'Não existe certo ou errado — é sobre como você se sente bem.',
          ),
          ChoiceWrap(options: [for (final f in c.fits) (f.key, f.label)], selected: fits, onChanged: (v) => setState(() => fits = v)),
          _label('Conforto indispensável'),
          ChoiceWrap(options: plain(c.comfort), selected: comfort, onChanged: (v) => setState(() => comfort = v)),
          _label('Onde as roupas costumam apertar ou sobrar? (opcional)'),
          TextField(
            controller: _fitNotes,
            maxLength: 1000,
            maxLines: 2,
            decoration: const InputDecoration(hintText: 'Ex.: calças apertam no quadril e sobram na cintura.'),
          ),
        ];
      case 4:
        final opts = [for (final o in c.colors) (o.key, o.label)];
        return [
          _title('5 · Cores', 'Cores que você ama usar', 'Você pode refinar depois com a análise de coloração (opcional).'),
          _ColorPicker(colors: c.colors, selected: colors, onChanged: (v) => setState(() => (colors = v, avoided = avoided.difference(v)))),
          _label('Cores que prefere evitar'),
          ChoiceWrap(options: opts, selected: avoided, onChanged: (v) => setState(() => (avoided = v, colors = colors.difference(v)))),
        ];
      default:
        return [
          _title('6 · Clima', 'Em que cidade você está?', 'Usamos só a cidade para buscar a previsão — nunca sua localização exata.'),
          DropdownButtonFormField<String>(
            initialValue: city,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Cidade'),
            items: [for (final o in c.cities) DropdownMenuItem(value: o.key, child: Text(o.label))],
            onChanged: (v) => setState(() => city = v),
          ),
          const SizedBox(height: Space.md),
          const Notice(
            'Por enquanto a lista traz as capitais. Escolha a mais próxima de você ou deixe em branco: os looks só não serão ajustados ao clima.',
          ),
          const SizedBox(height: Space.xl),
          Surface(
            onTap: () => context.push('/medidas'),
            child: Row(
              children: [
                const Icon(LucideIcons.ruler, color: AppColors.accent),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Medidas (opcional)', style: Theme.of(context).textTheme.titleSmall),
                      Text(
                        'Para sugestões de tamanho com base em tabelas reais. Pode ser depois.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const Icon(LucideIcons.chevronRight, color: AppColors.inkMuted),
              ],
            ),
          ),
        ];
    }
  }
}

class _ColorPicker extends StatelessWidget {
  const _ColorPicker({required this.colors, required this.selected, required this.onChanged});
  final List<Option> colors;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Space.sm,
    runSpacing: Space.sm,
    children: [
      for (final c in colors)
        FilterChip(
          avatar: ColorDot(c.hex!, size: 16),
          label: Text(c.label),
          selected: selected.contains(c.key),
          onSelected: (v) => onChanged(v ? {...selected, c.key} : ({...selected}..remove(c.key))),
        ),
    ],
  );
}

class _Done extends StatelessWidget {
  const _Done({required this.onAdd, required this.onLater});
  final VoidCallback onAdd, onLater;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: ListView(
        padding: Space.screen,
        shrinkWrap: true,
        children: [
          const Eyebrow('Tudo pronto'),
          const SizedBox(height: Space.sm),
          Text('Agora, as suas peças.', style: display(40)),
          const SizedBox(height: Space.md),
          Text(
            'Com cerca de 5 peças — 2 partes de cima, 2 de baixo e 1 calçado — eu já consigo montar o primeiro look. '
            'Pode ser com foto ou só com nome e cor.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.inkMuted),
          ),
          const SizedBox(height: Space.xxl),
          FilledButton.icon(onPressed: onAdd, icon: const Icon(LucideIcons.plus), label: const Text('Adicionar primeira peça')),
          const SizedBox(height: Space.sm),
          TextButton(onPressed: onLater, child: const Text('Explorar o app primeiro')),
        ],
      ),
    ),
  );
}
