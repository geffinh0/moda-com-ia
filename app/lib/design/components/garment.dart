import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../tokens.dart';

IconData categoryIcon(String category) => switch (category) {
  'top' => LucideIcons.shirt,
  'bottom' => LucideIcons.rulerDimensionLine,
  'one_piece' => LucideIcons.sparkles,
  'outerwear' => LucideIcons.layers,
  'shoes' => LucideIcons.footprints,
  'bag' => LucideIcons.shoppingBag,
  _ => LucideIcons.gem,
};

/// Consistent garment crop on a neutral ground. Falls back to a color field + icon.
class GarmentThumb extends StatelessWidget {
  const GarmentThumb(this.item, {super.key, this.size, this.radius = Radii.sm});
  final WardrobeItem item;
  final double? size;
  final Radius radius;
  @override
  Widget build(BuildContext context) {
    final hex = item.colorHex.isNotEmpty ? item.colorHex.first : null;
    final fallback = Container(
      color: hex != null ? hexColor(hex).withValues(alpha: 0.18) : AppColors.sageTint,
      alignment: Alignment.center,
      child: Icon(categoryIcon(item.category), color: hex != null ? hexColor(hex) : AppColors.deepForest, size: (size ?? 120) * 0.32),
    );
    return Semantics(
      image: true,
      label: 'Foto de ${item.name}',
      child: ClipRRect(
        borderRadius: BorderRadius.all(radius),
        child: SizedBox(
          width: size,
          height: size,
          child: ColoredBox(
            color: const Color(0xFFF1ECE1),
            child: item.thumbUrl == null
                ? fallback
                : Image.network(item.thumbUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback, gaplessPlayback: true),
          ),
        ),
      ),
    );
  }
}

class GarmentCard extends StatelessWidget {
  const GarmentCard(this.item, {super.key, this.onTap});
  final WardrobeItem item;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final status = item.laundry != 'clean' ? (item.laundry == 'dirty' ? 'Para lavar' : 'Lavando') : null;
    return Semantics(
      button: true,
      label: '${item.name}${status != null ? ', $status' : ''}${item.favorite ? ', favorita' : ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.all(Radii.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GarmentThumb(item),
                  if (item.favorite) const Positioned(top: 8, right: 8, child: _Pin(icon: LucideIcons.heart)),
                  if (status != null) Positioned(left: 8, bottom: 8, child: _Tag(status, icon: LucideIcons.washingMachine)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ui(14, weight: FontWeight.w600, color: AppColors.charcoal, height: 1.25),
            ),
            const SizedBox(height: 2),
            Text(item.wearCount == 0 ? 'Ainda não usada' : 'Usada ${item.wearCount}×', style: ui(12, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.icon});
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(6),
    decoration: const BoxDecoration(color: AppColors.paper, shape: BoxShape.circle),
    child: Icon(icon, size: 14, color: AppColors.clayDeep),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {required this.icon});
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: const BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.all(Radii.pill)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.warning),
        const SizedBox(width: 4),
        Text(
          text,
          style: ui(11, weight: FontWeight.w700, color: AppColors.charcoal),
        ),
      ],
    ),
  );
}
