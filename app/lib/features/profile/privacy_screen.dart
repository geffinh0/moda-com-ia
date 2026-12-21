import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/tokens.dart';

class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  static const _locked = {'terms', 'privacy_policy'};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final consents = ref.watch(consentsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacidade e dados')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, Space.md, 20, Space.xxxl),
            children: [
              Text('Você no controle.', style: display(32)),
              const SizedBox(height: Space.sm),
              Text(
                'Cada permissão tem uma finalidade só. Revogar não apaga o que você já cadastrou, mas impede novos usos daquele tipo.',
                style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
              ),
              const SizedBox(height: Space.xl),
              AsyncView<Json>(
                value: consents,
                onRetry: () => ref.invalidate(consentsProvider),
                data: (c) => Surface(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final (i, p) in List<Json>.from((c['purposes'] as List).map((e) => Map<String, dynamic>.from(e))).indexed) ...[
                        if (i > 0) const Divider(height: 1),
                        SwitchListTile(
                          value: p['granted'] == true,
                          title: Text(p['label']),
                          subtitle: _locked.contains(p['purpose']) ? const Text('Necessário para usar o app') : null,
                          onChanged: _locked.contains(p['purpose'])
                              ? null
                              : (v) => runAction(context, () async {
                                  await ref.read(apiProvider).put('/me/consents', {'purpose': p['purpose'], 'granted': v});
                                  ref.invalidate(consentsProvider);
                                }),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.sm),
              Text('Versão dos termos: ${consents.value?['version'] ?? '—'}', style: t.bodySmall),
              const SizedBox(height: Space.xl),
              const Notice(
                'O que nunca fazemos: usar suas fotos para treinar modelos, inferir identidade de gênero, saúde ou etnia a partir de '
                'imagens, vender seus dados ou mostrar anúncios disfarçados de recomendação.',
                title: 'Compromissos',
              ),
              const SizedBox(height: Space.xl),
              Text('Seus dados', style: t.titleMedium),
              const SizedBox(height: Space.sm),
              ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: 56,
                leading: const Icon(LucideIcons.download, color: AppColors.accent),
                title: const Text('Exportar meus dados'),
                subtitle: const Text('Arquivo JSON com perfil, peças, looks e conversas. Links das fotos valem 1 hora.'),
                onTap: () => _export(context, ref),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: 56,
                leading: const Icon(LucideIcons.trash2, color: AppColors.error),
                title: Text('Excluir minha conta', style: t.bodyLarge?.copyWith(color: AppColors.error)),
                subtitle: const Text('Apaga conta, fotos, medidas e histórico. Não dá para desfazer.'),
                onTap: () => _delete(context, ref),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    try {
      final data = await ref.read(apiProvider).get<Json>('/privacy/export');
      final text = const JsonEncoder.withIndent('  ').convert(data);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Seus dados'),
          content: SizedBox(
            width: 520,
            height: 360,
            child: SingleChildScrollView(child: SelectableText(text, style: ui(12, height: 1.4))),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (c.mounted) Navigator.pop(c);
                if (context.mounted) showMessage(context, 'Copiado para a área de transferência.');
              },
              child: const Text('Copiar'),
            ),
            FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Fechar')),
          ],
        ),
      );
    } catch (e) {
      if (context.mounted) showMessage(context, ApiClient.toApiException(e).message);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Excluir conta?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tudo será apagado: peças, fotos, looks, medidas, análises e conversas. Para confirmar, digite EXCLUIR.'),
              const SizedBox(height: Space.md),
              TextField(
                controller: ctrl,
                autofocus: true,
                onChanged: (_) => set(() {}),
                decoration: const InputDecoration(hintText: 'EXCLUIR'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: ctrl.text.trim() == 'EXCLUIR' ? () => Navigator.pop(c, true) : null,
              child: const Text('Excluir tudo'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(apiProvider).post('/privacy/delete-account', {'confirm': 'EXCLUIR'});
      await ref.read(apiProvider).tokens.clear();
      ref.read(sessionProvider.notifier).expired();
    } catch (e) {
      if (context.mounted) showMessage(context, ApiClient.toApiException(e).message);
    }
  }
}
