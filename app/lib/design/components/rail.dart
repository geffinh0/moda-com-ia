import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../tokens.dart';
import 'cutting_table.dart';

/// Categories that hang on the rail; the rest sit on the shelf.
const hangingCategories = {'top', 'one_piece', 'outerwear', 'bottom'};

/// One section of the wardrobe as furniture: garments hang from a rail on
/// real wooden hangers, shoes and bags stand on a walnut shelf. The rail
/// scrolls sideways like sliding hangers along a bar.
class WardrobeRail extends StatelessWidget {
  const WardrobeRail({super.key, required this.title, required this.items, required this.onTap, this.hanging = true});
  final String title;
  final List<WardrobeItem> items;
  final ValueChanged<WardrobeItem> onTap;
  final bool hanging;

  static const _itemWidth = 124.0;
  static const _height = 268.0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, Space.xl, 20, Space.sm),
        child: Semantics(
          header: true,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: title, style: display(24, italic: true)),
                TextSpan(text: '  ${items.length}', style: ui(14, color: AppColors.inkMuted, tabular: true)),
              ],
            ),
          ),
        ),
      ),
      SizedBox(
        height: _height,
        child: Stack(
          children: [
            if (hanging) const Positioned(left: 0, right: 0, top: 14, child: _Bar()) else const Positioned(left: 0, right: 0, top: 168, height: 18, child: _Shelf()),
            ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: items.length,
              itemBuilder: (_, i) => SizedBox(
                width: _itemWidth,
                child: _RailItem(items[i], hanging: hanging, onTap: () => onTap(items[i])),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Bar extends StatelessWidget {
  const _Bar();
  @override
  Widget build(BuildContext context) => Container(
    height: 7,
    decoration: BoxDecoration(
      borderRadius: const BorderRadius.all(Radius.circular(4)),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Couture.stone, Couture.taupe, Couture.obsidian.withValues(alpha: 0.9)],
      ),
      boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 6, offset: Offset(0, 3))],
    ),
  );
}

class _Shelf extends StatelessWidget {
  const _Shelf();
  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(boxShadow: [BoxShadow(color: Color(0x99000000), blurRadius: 10, offset: Offset(0, 6))]),
    child: ClipRect(child: TableSurface(glaze: 0.25)),
  );
}

class _RailItem extends StatelessWidget {
  const _RailItem(this.item, {required this.hanging, required this.onTap});
  final WardrobeItem item;
  final bool hanging;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = item.laundry != 'clean' ? (item.laundry == 'dirty' ? 'Para lavar' : 'Lavando') : null;
    final worn = item.wearCount == 0 ? 'Ainda não usada' : 'Usada ${item.wearCount}×';
    final away = status != null;
    return Semantics(
      button: true,
      label: '${item.name}, $worn${status != null ? ', $status' : ''}${item.favorite ? ', favorita' : ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 186,
                child: Opacity(
                  // A piece at the laundry is still on the rail, but faded.
                  opacity: away ? 0.45 : 1,
                  child: hanging ? _hangingPiece() : _shelfPiece(),
                ),
              ),
              const SizedBox(height: Space.sm),
              Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ui(13.5, weight: FontWeight.w600, color: AppColors.ink, height: 1.25)),
              const SizedBox(height: 2),
              Row(
                children: [
                  if (item.favorite) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(LucideIcons.heart, size: 12, color: AppColors.accent)),
                  Flexible(
                    child: Text(
                      status ?? worn,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ui(12, color: status != null ? AppColors.warning : AppColors.inkMuted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hangingPiece() => Column(
    children: [
      // The hook sits on the bar (bar at top 14; hook tip at the image top).
      const SizedBox(height: 6),
      Image.asset('assets/textures/cabide.webp', height: 40, excludeFromSemantics: true),
      Expanded(
        child: Transform.translate(offset: const Offset(0, -10), child: TablePiece(item, alignment: Alignment.topCenter)),
      ),
    ],
  );

  Widget _shelfPiece() => Column(
    children: [
      const Spacer(flex: 2),
      Expanded(flex: 5, child: TablePiece(item, alignment: Alignment.bottomCenter)),
      const SizedBox(height: 18), // the shelf board passes here
    ],
  );
}
