import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/components/garment.dart';
import '../../design/components/outfit_card.dart';
import '../../design/tokens.dart';

/// Shared outfit operations (Today + Stylist). Each returns the updated outfit or null.
class OutfitOps {
  OutfitOps(this.ref, this.context);
  final WidgetRef ref;
  final BuildContext context;
  ApiClient get _api => ref.read(apiProvider);

  Future<Outfit?> _status(Outfit o, String action, String msg) async {
    Outfit? out;
    await runAction(context, () async {
      out = Outfit(await _api.post<Json>('/outfits/${o.id}/status', {'action': action}));
      ref.invalidate(savedOutfitsProvider);
      if (action == 'wear') invalidateWardrobe(ref);
    }, success: msg);
    return out;
  }

  Future<Outfit?> toggleSave(Outfit o) {
    final saved = o.status == 'saved' || o.status == 'worn';
    return _status(o, saved ? 'unsave' : 'save', saved ? 'Look removido dos salvos.' : 'Look salvo.');
  }

  Future<Outfit?> wear(Outfit o) => _status(o, 'wear', 'Registrado: você vai usar este look hoje.');

  Future<Outfit?> explainAI(Outfit o) async {
    Outfit? out;
    final consents = await ref.read(consentsProvider.future).catchError((_) => <String, dynamic>{});
    if (!context.mounted) return null;
    if (!consentGranted(consents, 'ai_text_processing')) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Usar IA para explicar?'),
          content: const Text(
            'Vou enviar ao nosso modelo de linguagem apenas os nomes, cores e tipos das peças deste look, a ocasião e o clima. '
            'Nenhuma foto e nenhuma medida corporal. A explicação por regras continua disponível sem isso.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Agora não')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Permitir')),
          ],
        ),
      );
      if (ok != true) return null;
      try {
        await _api.put('/me/consents', {'purpose': 'ai_text_processing', 'granted': true});
        ref.invalidate(consentsProvider);
      } catch (e) {
        if (context.mounted) showMessage(context, ApiClient.toApiException(e).message);
        return null;
      }
    }
    if (!context.mounted) return null;
    await runAction(context, () async {
      await _api.post('/outfits/${o.id}/explain-ai');
      out = Outfit(await _api.get<Json>('/outfits/${o.id}'));
    });
    return out;
  }

  Future<Outfit?> swap(Outfit o) async {
    final pieces = o.pieces.where((p) => p.role != 'bag' || o.pieces.length > 1).toList();
    final role = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: Space.lg),
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, Space.sm), child: Text('Qual peça você quer trocar?')),
            for (final p in pieces)
              ListTile(
                minTileHeight: 64,
                leading: GarmentThumb(p.item, size: 48),
                title: Text(p.item.name),
                subtitle: Text(p.roleLabel),
                onTap: () => Navigator.pop(c, p.role),
              ),
          ],
        ),
      ),
    );
    if (role == null || !context.mounted) return null;
    List<Json> options = [];
    try {
      final r = await _api.get<Json>('/outfits/${o.id}/swap-options', query: {'role': role});
      options = List<Json>.from((r['options'] as List).map((e) => Map<String, dynamic>.from(e)));
    } catch (e) {
      if (context.mounted) showMessage(context, ApiClient.toApiException(e).message);
      return null;
    }
    if (!context.mounted) return null;
    if (options.isEmpty) {
      showMessage(context, 'Não encontrei outra peça disponível que combine nessa posição.');
      return null;
    }
    final pick = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: Space.lg),
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, Space.sm), child: Text('Alternativas que combinam com o resto do look')),
            for (final opt in options)
              Builder(
                builder: (_) {
                  final item = WardrobeItem(Map<String, dynamic>.from(opt['item']));
                  return ListTile(
                    minTileHeight: 64,
                    leading: GarmentThumb(item, size: 48),
                    title: Text(item.name),
                    onTap: () => Navigator.pop(c, item.id),
                  );
                },
              ),
          ],
        ),
      ),
    );
    if (pick == null || !context.mounted) return null;
    Outfit? out;
    await runAction(context, () async {
      out = Outfit(await _api.post<Json>('/outfits/${o.id}/swap-item', {'role': role, 'replacement_item_id': pick}));
    }, success: 'Peça trocada.');
    return out;
  }

  Future<void> feedback(Outfit o) async {
    final cat = await ref.read(catalogProvider.future);
    if (!context.mounted) return;
    final type = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: Space.lg),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, Space.sm),
              child: Text('O que achou? Isso ajusta as próximas sugestões.'),
            ),
            for (final f in cat.feedbackTypes)
              ListTile(
                minTileHeight: 52,
                leading: const Icon(LucideIcons.messageSquare, size: 18),
                title: Text(f.label),
                onTap: () => Navigator.pop(c, f.key),
              ),
          ],
        ),
      ),
    );
    if (type == null || !context.mounted) return;
    await runAction(
      context,
      () => _api.post('/outfits/${o.id}/feedback', {'feedback_type': type}),
      success: 'Obrigado — vou levar isso em conta.',
    );
  }
}

/// A full interactive outfit card that manages its own copy of the outfit.
class LiveOutfitCard extends ConsumerStatefulWidget {
  const LiveOutfitCard({super.key, required this.outfit, this.onRegenerate, this.compact = false, this.onPieceTap, this.overlay});
  final Outfit outfit;
  final VoidCallback? onRegenerate;
  final bool compact;
  final void Function(OutfitPiece)? onPieceTap;
  final Widget? overlay;
  @override
  ConsumerState<LiveOutfitCard> createState() => _LiveOutfitCardState();
}

class _LiveOutfitCardState extends ConsumerState<LiveOutfitCard> {
  late Outfit o = widget.outfit;
  bool busy = false;

  @override
  void didUpdateWidget(LiveOutfitCard old) {
    super.didUpdateWidget(old);
    if (old.outfit.id != widget.outfit.id) o = widget.outfit;
  }

  Future<void> _do(Future<Outfit?> Function(OutfitOps) f) async {
    if (busy) return;
    setState(() => busy = true);
    final r = await f(OutfitOps(ref, context));
    if (mounted) setState(() => (busy = false, o = r ?? o));
  }

  @override
  Widget build(BuildContext context) => _OutfitCardHost(
    outfit: o,
    busy: busy,
    compact: widget.compact,
    overlay: widget.overlay,
    onPieceTap: widget.onPieceTap,
    onSave: () => _do((x) => x.toggleSave(o)),
    onWear: () => _do((x) => x.wear(o)),
    onSwap: () => _do((x) => x.swap(o)),
    onFeedback: () => _do((x) async {
      await x.feedback(o);
      return null;
    }),
    onExplainAI: o.ai == null ? () => _do((x) => x.explainAI(o)) : null,
    onRegenerate: widget.onRegenerate,
  );
}

class _OutfitCardHost extends StatelessWidget {
  const _OutfitCardHost({
    required this.outfit,
    required this.busy,
    required this.compact,
    this.overlay,
    this.onPieceTap,
    this.onSave,
    this.onWear,
    this.onSwap,
    this.onFeedback,
    this.onExplainAI,
    this.onRegenerate,
  });
  final Outfit outfit;
  final bool busy, compact;
  final Widget? overlay;
  final void Function(OutfitPiece)? onPieceTap;
  final VoidCallback? onSave, onWear, onSwap, onFeedback, onExplainAI, onRegenerate;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      OutfitCard(
        outfit,
        compact: compact,
        overlay: overlay,
        onPieceTap: onPieceTap,
        actions: OutfitActions(
          onSave: onSave,
          onWear: onWear,
          onSwap: onSwap,
          onFeedback: onFeedback,
          onExplainAI: onExplainAI,
          onRegenerate: onRegenerate,
        ),
      ),
      if (busy)
        Positioned(
          top: 8,
          right: 8,
          child: Semantics(
            label: 'Atualizando look',
            child: const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        ),
    ],
  );
}
