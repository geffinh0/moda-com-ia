import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../tokens.dart';
import 'basics.dart';
import 'cutting_table.dart';

class OutfitActions {
  const OutfitActions({this.onSave, this.onWear, this.onSwap, this.onRegenerate, this.onFeedback, this.onExplainAI});
  final VoidCallback? onSave, onWear, onSwap, onRegenerate, onFeedback, onExplainAI;
}

class OutfitCard extends StatelessWidget {
  const OutfitCard(this.outfit, {super.key, this.actions = const OutfitActions(), this.compact = false, this.onPieceTap, this.overlay});
  final Outfit outfit;
  final OutfitActions actions;
  final bool compact;
  final void Function(OutfitPiece)? onPieceTap;

  /// Composition drawn on the table under the pieces (see [CuttingTable.overlay]).
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final saved = outfit.status == 'saved' || outfit.status == 'worn';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CuttingTable(outfit, onPieceTap: onPieceTap, aspectRatio: compact ? 1 : 4 / 5, overlay: overlay),
        const SizedBox(height: Space.lg),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (outfit.occasionLabel != null) Eyebrow(outfit.occasionLabel!),
              const SizedBox(height: 4),
              Text(
                outfit.pieces.where((p) => p.role != 'bag').map((p) => p.item.name).join(' + '),
                style: ui(compact ? 16 : 18, weight: FontWeight.w600, color: AppColors.ink, height: 1.35),
              ),
              const SizedBox(height: Space.lg),
              if (outfit.ai != null) ...[_AIBlock(outfit.ai!), const SizedBox(height: Space.lg)],
              Text('Por que funciona', style: t.labelMedium),
              const SizedBox(height: Space.sm),
              for (final w in outfit.why.take(compact ? 2 : 4)) _Bullet(w),
              for (final c in outfit.conditions) _Bullet(c, icon: outfit.weatherAdjusted ? LucideIcons.cloudSun : LucideIcons.cloudOff),
              for (final m in outfit.missing) ...[
                const SizedBox(height: Space.sm),
                Notice(m['message'] ?? '', kind: NoticeKind.warning, title: 'Peça faltando'),
              ],
              if (!compact && outfit.swaps.isNotEmpty) ...[
                const SizedBox(height: Space.md),
                Text('Dá para trocar', style: t.labelMedium),
                const SizedBox(height: Space.sm),
                for (final s in outfit.swaps.take(2)) _Bullet(s['suggestion'] ?? ''),
              ],
              const SizedBox(height: Space.xs),
              Text('Todas as peças são do seu guarda-roupa.', style: t.bodySmall),
            ],
          ),
        ),
        const SizedBox(height: Space.lg),
        Row(
          children: [
            if (actions.onSave != null)
              Expanded(
                child: FilledButton(onPressed: actions.onSave, child: Text(saved ? 'Salvo' : 'Salvar look')),
              ),
            if (actions.onSave != null && actions.onWear != null) const SizedBox(width: Space.sm),
            if (actions.onWear != null)
              Expanded(child: OutlinedButton(onPressed: actions.onWear, child: const Text('Vou usar'))),
          ],
        ),
        const SizedBox(height: Space.xs),
        Wrap(
          spacing: Space.xs,
          children: [
            if (actions.onSwap != null) TextButton(onPressed: actions.onSwap, child: const Text('Trocar peça')),
            if (actions.onRegenerate != null) TextButton(onPressed: actions.onRegenerate, child: const Text('Outro look')),
            if (actions.onFeedback != null) TextButton(onPressed: actions.onFeedback, child: const Text('Opinar')),
            if (actions.onExplainAI != null && outfit.ai == null)
              TextButton(onPressed: actions.onExplainAI, child: const Text('Explicação da IA')),
          ],
        ),
      ],
    );
  }
}

class _AIBlock extends StatelessWidget {
  const _AIBlock(this.ai);
  final Json ai;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(Space.md),
    decoration: const BoxDecoration(color: AppColors.terraTint, borderRadius: BorderRadius.all(Radii.md)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(LucideIcons.sparkles, size: 14, color: AppColors.terraText),
            const SizedBox(width: 6),
            Text(
              'Texto gerado por IA (${ai['model']})',
              style: ui(12, weight: FontWeight.w700, color: AppColors.terraText),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(ai['resumo'] ?? '', style: display(19, height: 1.25)),
        if ((ai['dica_extra'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(ai['dica_extra'], style: ui(14, color: AppColors.ink)),
        ],
      ],
    ),
  );
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text, {this.icon});
  final String text;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.sm),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A short brass tick, like a mark on a pattern; an icon only where it carries meaning (weather).
        SizedBox(
          width: 18,
          child: icon != null
              ? Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 15, color: AppColors.accent))
              : Padding(padding: const EdgeInsets.only(top: 10), child: Container(height: 1, width: 12, color: Couture.brass)),
        ),
        const SizedBox(width: Space.sm),
        Expanded(child: Text(text, style: ui(15, color: AppColors.ink, height: 1.45))),
      ],
    ),
  );
}
