import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../tokens.dart';
import 'basics.dart';
import 'garment.dart';

/// Editorial collage: the main piece large, the rest stacked beside it.
class OutfitCollage extends StatelessWidget {
  const OutfitCollage(this.outfit, {super.key, this.height = 300, this.onPieceTap});
  final Outfit outfit;
  final double height;
  final void Function(OutfitPiece)? onPieceTap;

  @override
  Widget build(BuildContext context) {
    final pieces = [...outfit.pieces];
    final mainIdx = pieces.indexWhere((p) => p.role == 'one_piece' || p.role == 'top');
    final main = pieces.removeAt(mainIdx < 0 ? 0 : mainIdx);
    final side = pieces.take(4).toList();
    Widget tile(OutfitPiece p) => Semantics(
      button: onPieceTap != null,
      label: '${p.roleLabel}: ${p.item.name}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onPieceTap == null ? null : () => onPieceTap!(p),
        borderRadius: const BorderRadius.all(Radii.sm),
        child: Stack(
          fit: StackFit.expand,
          children: [
            GarmentThumb(p.item),
            Positioned(
              left: 6,
              bottom: 6,
              right: 6,
              child: Text(
                p.item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ui(
                  11,
                  weight: FontWeight.w600,
                  color: AppColors.charcoal,
                ).copyWith(background: Paint()..color = AppColors.paper.withValues(alpha: 0.88)),
              ),
            ),
          ],
        ),
      ),
    );
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 3, child: tile(main)),
          if (side.isNotEmpty) ...[
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  for (var i = 0; i < side.length; i++) ...[if (i > 0) const SizedBox(height: 6), Expanded(child: tile(side[i]))],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class OutfitActions {
  const OutfitActions({this.onSave, this.onWear, this.onSwap, this.onRegenerate, this.onFeedback, this.onExplainAI});
  final VoidCallback? onSave, onWear, onSwap, onRegenerate, onFeedback, onExplainAI;
}

class OutfitCard extends StatelessWidget {
  const OutfitCard(this.outfit, {super.key, this.actions = const OutfitActions(), this.compact = false, this.onPieceTap});
  final Outfit outfit;
  final OutfitActions actions;
  final bool compact;
  final void Function(OutfitPiece)? onPieceTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final saved = outfit.status == 'saved' || outfit.status == 'worn';
    return Surface(
      padding: const EdgeInsets.all(Space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OutfitCollage(outfit, height: compact ? 220 : 320, onPieceTap: onPieceTap),
          const SizedBox(height: Space.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (outfit.occasionLabel != null) Eyebrow(outfit.occasionLabel!),
                const SizedBox(height: 4),
                Text(outfit.pieces.where((p) => p.role != 'bag').map((p) => p.item.name).join(' + '), style: t.titleMedium),
                const SizedBox(height: Space.md),
                if (outfit.ai != null) ...[_AIBlock(outfit.ai!), const SizedBox(height: Space.md)],
                Text('Por que funciona', style: t.labelMedium),
                const SizedBox(height: 6),
                for (final w in outfit.why.take(compact ? 2 : 4)) _Bullet(w, LucideIcons.check),
                for (final c in outfit.conditions) _Bullet(c, outfit.weatherAdjusted ? LucideIcons.cloudSun : LucideIcons.cloudOff),
                for (final m in outfit.missing) ...[
                  const SizedBox(height: Space.sm),
                  Notice(m['message'] ?? '', kind: NoticeKind.warning, title: 'Peça faltando'),
                ],
                if (!compact && outfit.swaps.isNotEmpty) ...[
                  const SizedBox(height: Space.md),
                  Text('Dá para trocar', style: t.labelMedium),
                  const SizedBox(height: 6),
                  for (final s in outfit.swaps.take(2)) _Bullet(s['suggestion'] ?? '', LucideIcons.repeat),
                ],
                const SizedBox(height: Space.xs),
                Text('Todas as peças são do seu guarda-roupa.', style: t.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: Space.md),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              if (actions.onSave != null)
                FilledButton.icon(
                  onPressed: actions.onSave,
                  icon: Icon(saved ? LucideIcons.bookmarkCheck : LucideIcons.bookmark, size: 18),
                  label: Text(saved ? 'Salvo' : 'Salvar look'),
                ),
              if (actions.onWear != null)
                OutlinedButton.icon(
                  onPressed: actions.onWear,
                  icon: const Icon(LucideIcons.circleCheck, size: 18),
                  label: const Text('Vou usar'),
                ),
              if (actions.onSwap != null)
                OutlinedButton.icon(
                  onPressed: actions.onSwap,
                  icon: const Icon(LucideIcons.repeat, size: 18),
                  label: const Text('Trocar peça'),
                ),
              if (actions.onRegenerate != null)
                OutlinedButton.icon(
                  onPressed: actions.onRegenerate,
                  icon: const Icon(LucideIcons.refreshCw, size: 18),
                  label: const Text('Outro look'),
                ),
              if (actions.onFeedback != null)
                TextButton.icon(
                  onPressed: actions.onFeedback,
                  icon: const Icon(LucideIcons.messageSquare, size: 18),
                  label: const Text('Opinar'),
                ),
              if (actions.onExplainAI != null && outfit.ai == null)
                TextButton.icon(
                  onPressed: actions.onExplainAI,
                  icon: const Icon(LucideIcons.sparkles, size: 18),
                  label: const Text('Explicação da IA'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AIBlock extends StatelessWidget {
  const _AIBlock(this.ai);
  final Json ai;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(Space.md),
    decoration: const BoxDecoration(color: AppColors.clayTint, borderRadius: BorderRadius.all(Radii.md)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(LucideIcons.sparkles, size: 14, color: AppColors.clayDeep),
            const SizedBox(width: 6),
            Text(
              'Texto gerado por IA (${ai['model']})',
              style: ui(12, weight: FontWeight.w700, color: AppColors.clayDeep),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(ai['resumo'] ?? '', style: display(19, height: 1.25)),
        if ((ai['dica_extra'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(ai['dica_extra'], style: ui(14, color: AppColors.charcoal)),
        ],
      ],
    ),
  );
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text, this.icon);
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Icon(icon, size: 15, color: AppColors.forest),
        ),
        const SizedBox(width: Space.sm),
        Expanded(
          child: Text(text, style: ui(14, color: AppColors.charcoal, height: 1.4)),
        ),
      ],
    ),
  );
}
