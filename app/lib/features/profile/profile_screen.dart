import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/tokens.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider);
    final sp = ref.watch(styleProfileProvider).value;
    final cat = ref.watch(catalogProvider).value;
    final t = Theme.of(context).textTheme;
    final name = me?['display_name'] as String?;
    final city = cat?.cities.where((c) => c.key == me?['city_code']).firstOrNull?.label;
    final tags = [...List<String>.from(sp?['preferred_style_tags'] ?? []), ...List<String>.from(sp?['style_goals'] ?? [])];

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, Space.xxxl),
          children: [
            const Eyebrow('Sua conta'),
            const SizedBox(height: Space.sm),
            Semantics(header: true, child: Text(name ?? 'Perfil', style: display(36))),
            const SizedBox(height: 4),
            Text([me?['email'], ?city].join(' · '), style: t.bodySmall),
            const SizedBox(height: Space.xl),
            Surface(
              color: AppColors.raised,
              onTap: () => context.push('/estilo'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('Seu estilo', style: t.titleMedium),
                      const Spacer(),
                      const Icon(LucideIcons.pencil, size: 18, color: AppColors.inkStrong),
                    ],
                  ),
                  const SizedBox(height: Space.sm),
                  Text(
                    tags.isEmpty ? 'Conte como você gosta de se vestir para sugestões mais certeiras.' : tags.take(6).join(' · '),
                    style: t.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.xl),
            _Group(
              children: [
                _Row(icon: LucideIcons.user, title: 'Nome e cidade', onTap: () => _editAccount(context, ref, me, cat)),
                _Row(
                  icon: LucideIcons.ruler,
                  title: 'Medidas',
                  subtitle: 'Privadas — usadas só para tamanhos',
                  onTap: () => context.push('/medidas'),
                ),
                _Row(icon: LucideIcons.palette, title: 'Coloração pessoal', onTap: () => context.push('/cores')),
              ],
            ),
            const SizedBox(height: Space.lg),
            _Group(
              children: [
                _Row(
                  icon: LucideIcons.shieldCheck,
                  title: 'Privacidade e dados',
                  subtitle: 'Permissões, exportar, excluir conta',
                  onTap: () => context.push('/privacidade'),
                ),
                _Row(
                  icon: LucideIcons.fileText,
                  title: 'Licenças de código aberto',
                  onTap: () => showLicensePage(context: context, applicationName: 'Personal Stylist AI'),
                ),
              ],
            ),
            const SizedBox(height: Space.xl),
            OutlinedButton.icon(
              onPressed: () => ref.read(sessionProvider.notifier).logout(),
              icon: const Icon(LucideIcons.logOut, size: 18),
              label: const Text('Sair'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editAccount(BuildContext context, WidgetRef ref, Json? me, Catalog? cat) async {
    final name = TextEditingController(text: me?['display_name'] ?? '');
    String? city = me?['city_code'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Nome e cidade'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'Como prefere ser chamado(a)'),
              ),
              const SizedBox(height: Space.md),
              DropdownButtonFormField<String>(
                initialValue: city,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Cidade (para o clima)'),
                items: [for (final o in cat?.cities ?? const <Option>[]) DropdownMenuItem(value: o.key, child: Text(o.label))],
                onChanged: (v) => set(() => city = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    final newName = name.text.trim();
    name.dispose();
    if (ok != true || !context.mounted) return;
    await runAction(context, () async {
      await ref.read(apiProvider).patch('/me/profile', {'display_name': newName.isEmpty ? null : newName, 'city_code': ?city});
      await ref.read(sessionProvider.notifier).refreshMe();
    }, success: 'Dados atualizados.');
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Surface(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, c) in children.indexed) ...[if (i > 0) const Divider(height: 1, indent: 56), c],
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    minTileHeight: 56,
    leading: Icon(icon, color: AppColors.accent),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    trailing: const Icon(LucideIcons.chevronRight, size: 18, color: AppColors.inkMuted),
    onTap: onTap,
  );
}
