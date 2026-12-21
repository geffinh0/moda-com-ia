import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../tokens.dart';

/// Where each role lies on the table, as fractions of the table, plus a small
/// turn so the flat lay looks placed by hand. Tuned in the Couture Lab (E01).
class _Lay {
  const _Lay(this.rect, this.turns);
  final Rect rect;
  final double turns;
}

const _lay = <String, _Lay>{
  'outerwear': _Lay(Rect.fromLTWH(0.03, 0.05, 0.48, 0.50), -0.012),
  'top': _Lay(Rect.fromLTWH(0.36, 0.03, 0.42, 0.38), 0.008),
  'bottom': _Lay(Rect.fromLTWH(0.33, 0.38, 0.30, 0.56), -0.006),
  'one_piece': _Lay(Rect.fromLTWH(0.30, 0.04, 0.40, 0.86), 0.004),
  'shoes': _Lay(Rect.fromLTWH(0.66, 0.66, 0.29, 0.29), 0.02),
  'bag': _Lay(Rect.fromLTWH(0.65, 0.36, 0.32, 0.27), -0.015),
  'accessory': _Lay(Rect.fromLTWH(0.06, 0.66, 0.22, 0.24), 0.03),
};

const _paintOrder = ['bottom', 'one_piece', 'top', 'outerwear', 'accessory', 'bag', 'shoes'];

/// The look laid out on a cutting table: walnut under a Deep Forest glaze,
/// chalk pattern lines, every piece where it would sit on a body.
///
/// Honest about the photos: a cutout (background removed) lies directly on
/// the table with a contact shadow; a photo that still has its background is
/// pinned as a print ("ficha") instead of pretending to be a cutout; a piece
/// without a photo is a fabric tag with its colour and name.
class CuttingTable extends StatelessWidget {
  const CuttingTable(this.outfit, {super.key, this.onPieceTap, this.aspectRatio = 4 / 5, this.overlay});
  final Outfit outfit;
  final void Function(OutfitPiece)? onPieceTap;
  final double aspectRatio;

  /// Optional composition drawn between the table and the pieces (a date numeral).
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final pieces = [...outfit.pieces]..sort((a, b) => _rank(a.role).compareTo(_rank(b.role)));
    final hasOuter = pieces.any((p) => p.role == 'outerwear');
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: LayoutBuilder(
        builder: (context, c) {
          final size = c.biggest;
          return ClipRRect(
            borderRadius: const BorderRadius.all(Radii.lg),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const TableSurface(),
                const CustomPaint(painter: _PatternLines()),
                ?overlay,
                for (final p in pieces) _placed(p, size, shiftTop: !hasOuter),
              ],
            ),
          );
        },
      ),
    );
  }

  static int _rank(String role) {
    final i = _paintOrder.indexOf(role);
    return i < 0 ? _paintOrder.length : i;
  }

  Widget _placed(OutfitPiece p, Size size, {required bool shiftTop}) {
    var lay = _lay[p.role] ?? _lay['accessory']!;
    // Without a third piece the top takes the left of the table.
    if (shiftTop && p.role == 'top') lay = const _Lay(Rect.fromLTWH(0.12, 0.04, 0.50, 0.40), -0.01);
    final r = Rect.fromLTWH(lay.rect.left * size.width, lay.rect.top * size.height, lay.rect.width * size.width,
        lay.rect.height * size.height);
    return Positioned.fromRect(
      rect: r,
      child: Semantics(
        button: onPieceTap != null,
        label: '${p.roleLabel}: ${p.item.name}',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPieceTap == null ? null : () => onPieceTap!(p),
          child: Transform.rotate(angle: lay.turns * 2 * math.pi, child: TablePiece(p.item)),
        ),
      ),
    );
  }
}

/// Walnut veneer (Poly Haven, CC0) under a Deep Forest glaze.
class TableSurface extends StatelessWidget {
  const TableSurface({super.key, this.glaze = 0.78});
  final double glaze;
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(color: Couture.walnut),
      Image.asset('assets/textures/walnut.webp', repeat: ImageRepeat.repeat, scale: 1.6, fit: BoxFit.none, excludeFromSemantics: true),
      ColoredBox(color: Couture.deepForest.withValues(alpha: glaze)),
    ],
  );
}

/// One garment as it lies on the table.
class TablePiece extends StatelessWidget {
  const TablePiece(this.item, {super.key, this.alignment = Alignment.center});
  final WardrobeItem item;

  /// Where a cutout sits in its box (bottom for things standing on a shelf).
  final Alignment alignment;
  @override
  Widget build(BuildContext context) {
    final url = item.imageUrl ?? item.thumbUrl;
    if (url == null) return _Tag(item);
    if (item.cutout) return _Cutout(url, alignment: alignment, fallback: _Tag(item));
    return _Print(url, fallback: _Tag(item));
  }
}

class _Cutout extends StatelessWidget {
  const _Cutout(this.url, {required this.fallback, required this.alignment});
  final String url;
  final Alignment alignment;
  final Widget fallback;
  @override
  Widget build(BuildContext context) {
    Widget img({ColorFilter? filter}) => Image.network(
      url,
      fit: BoxFit.contain,
      alignment: alignment,
      gaplessPlayback: true,
      color: filter == null ? null : const Color(0x8C000000),
      colorBlendMode: filter == null ? null : BlendMode.srcIn,
      errorBuilder: (_, _, _) => filter == null ? fallback : const SizedBox.shrink(),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        // Contact shadow from the cutout's own alpha.
        Transform.translate(
          offset: const Offset(2, 5),
          child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5), child: img(filter: const ColorFilter.mode(Colors.black, BlendMode.srcIn))),
        ),
        img(),
      ],
    );
  }
}

class _Print extends StatelessWidget {
  const _Print(this.url, {required this.fallback});
  final String url;
  final Widget fallback;
  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: 4 / 5,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Couture.chalk,
          boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(1, 4))],
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Image.network(url, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => fallback),
        ),
      ),
    ),
  );
}

/// No photo: a fabric tag in the garment's colour with its name.
class _Tag extends StatelessWidget {
  const _Tag(this.item);
  final WardrobeItem item;
  @override
  Widget build(BuildContext context) {
    final swatch = item.colorHex.isNotEmpty ? hexColor(item.colorHex.first) : Couture.stone;
    return Center(
      child: FittedBox(
        child: Container(
          width: 120,
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          decoration: const BoxDecoration(
            color: Couture.bone,
            boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(1, 3))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(height: 64, color: swatch),
              const SizedBox(height: 8),
              Text(item.name, maxLines: 3, style: display(15, italic: true, color: Couture.obsidian, height: 1.1)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Chalk pattern lines: a seam curve top and bottom, dashed like a pattern.
class _PatternLines extends CustomPainter {
  const _PatternLines();
  @override
  void paint(Canvas canvas, Size size) {
    final solid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Couture.brass.withValues(alpha: 0.55);
    final dashed = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Couture.bone.withValues(alpha: 0.22);
    for (final (y, flip) in [(0.10, false), (0.93, true)]) {
      final p = Path()
        ..moveTo(size.width * 0.08, size.height * y)
        ..cubicTo(size.width * 0.35, size.height * (y + (flip ? 0.04 : -0.05)), size.width * 0.6, size.height * (y + (flip ? -0.05 : 0.06)),
            size.width * 0.92, size.height * (y + (flip ? 0.02 : -0.03)));
      canvas.drawPath(p, solid);
      final offset = p.shift(Offset(0, flip ? -7 : 7));
      for (final m in offset.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 9) {
          canvas.drawPath(m.extractPath(d, d + 5), dashed);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PatternLines old) => false;
}
