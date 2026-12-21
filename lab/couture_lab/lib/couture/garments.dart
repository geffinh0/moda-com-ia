import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'photos.dart';
import 'tokens.dart';

/// Garments are real photographs (Unsplash License, cut out with an MIT
/// model — see assets/CREDITS.md). The vector silhouettes below are only a
/// fallback when an image fails to decode (and what widget tests render,
/// since they don't decode assets). Laying clothes on a table shows a look
/// without depicting a body, so no body type becomes the implicit default.
enum Cut { tee, shirt, blazer, trousers, skirt, dress, loafer, sneaker, bag }

enum Slot { outer, top, bottom, onePiece, shoes, bag }

extension SlotLabel on Slot {
  String get label => switch (this) {
        Slot.outer => 'Terceira peça',
        Slot.top => 'Parte de cima',
        Slot.bottom => 'Parte de baixo',
        Slot.onePiece => 'Peça única',
        Slot.shoes => 'Calçado',
        Slot.bag => 'Acessório',
      };
}

class Garment {
  const Garment(this.id, this.name, this.cut, this.color, {required this.photoAspect, this.timesWorn = 0, this.hasHanger = false});
  final String id;
  final String name;
  final Cut cut;
  final Color color; // dominant colour of the photo (fallback + UI accents)
  final double photoAspect; // width / height of the cut-out photo
  final int timesWorn;
  final bool hasHanger; // photographed on its own hanger

  Slot get slot => switch (cut) {
        Cut.tee || Cut.shirt => Slot.top,
        Cut.blazer => Slot.outer,
        Cut.trousers || Cut.skirt => Slot.bottom,
        Cut.dress => Slot.onePiece,
        Cut.loafer || Cut.sneaker => Slot.shoes,
        Cut.bag => Slot.bag,
      };

  /// width / height of the drawing box: the photo's when it's loaded.
  double get aspect => PhotoBank.photo(id) != null ? photoAspect : _vectorAspect;

  double get _vectorAspect => switch (cut) {
        Cut.tee => 1 / 0.95,
        Cut.shirt => 1 / 1.08,
        Cut.blazer => 1 / 1.18,
        Cut.trousers => 0.56,
        Cut.skirt => 0.72,
        Cut.dress => 0.62,
        Cut.loafer || Cut.sneaker => 1 / 0.46,
        Cut.bag => 1 / 0.86,
      };

  @override
  bool operator ==(Object other) => other is Garment && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

const wardrobe = <Garment>[
  Garment('camisa', 'Camisa branca', Cut.shirt, Color(0xFFE6E4DF), photoAspect: 0.689, timesWorn: 14, hasHanger: true),
  Garment('trico', 'Tricô de lã', Cut.tee, Color(0xFF7A4A3A), photoAspect: 1.457, timesWorn: 9),
  Garment('alfaiataria', 'Calça de alfaiataria', Cut.trousers, Color(0xFFCBBFAE), photoAspect: 0.619, timesWorn: 11),
  Garment('jeans', 'Jeans azul', Cut.trousers, Color(0xFF34507A), photoAspect: 0.518, timesWorn: 22),
  Garment('blazer', 'Blazer preto', Cut.blazer, Color(0xFF232323), photoAspect: 0.744, timesWorn: 7, hasHanger: true),
  Garment('vestido', 'Vestido de linho', Cut.dress, Color(0xFFC9D0C8), photoAspect: 0.326, timesWorn: 2, hasHanger: true),
  Garment('mocassim', 'Mocassim de camurça', Cut.loafer, Color(0xFF9A6A3A), photoAspect: 0.726, timesWorn: 18),
  Garment('tenis', 'Tênis branco', Cut.sneaker, Color(0xFFEDEDED), photoAspect: 1.051, timesWorn: 25),
  Garment('bolsa', 'Bolsa de couro', Cut.bag, Color(0xFF8A4A22), photoAspect: 1.118, timesWorn: 12),
];

Garment byId(String id) => wardrobe.firstWhere((g) => g.id == id);

/// A look: one garment per slot. A dress replaces top + bottom.
class Look {
  const Look(this.name, this.pieces, {this.reason = ''});
  final String name;
  final Map<Slot, Garment> pieces;
  final String reason;

  Look swap(Garment g) {
    final next = Map<Slot, Garment>.of(pieces);
    if (g.slot == Slot.onePiece) {
      next.remove(Slot.top);
      next.remove(Slot.bottom);
    } else if (g.slot == Slot.top || g.slot == Slot.bottom) {
      next.remove(Slot.onePiece);
    }
    next[g.slot] = g;
    return Look(name, next, reason: reason);
  }

  String get semanticsLabel => '$name: ${pieces.values.map((g) => g.name).join(', ')}';
}

final sampleLooks = <Look>[
  Look('Reunião com sol', {
    Slot.outer: byId('blazer'),
    Slot.top: byId('camisa'),
    Slot.bottom: byId('alfaiataria'),
    Slot.shoes: byId('mocassim'),
    Slot.bag: byId('bolsa'),
  }, reason: 'Camadas leves para 23 °C; o blazer sai se esquentar.'),
  Look('Sábado na feira', {
    Slot.top: byId('trico'),
    Slot.bottom: byId('jeans'),
    Slot.shoes: byId('tenis'),
  }, reason: 'Tecidos que aguentam caminhar e chuva fraca.'),
  Look('Jantar tranquilo', {
    Slot.onePiece: byId('vestido'),
    Slot.outer: byId('blazer'),
    Slot.shoes: byId('mocassim'),
    Slot.bag: byId('bolsa'),
  }, reason: 'O linho respira; o blazer resolve a noite mais fresca.'),
];

/// Where each slot sits in a flat lay, as fractions of the canvas, plus a
/// small rotation. Overlap is intentional: pieces are laid on each other the
/// way a stylist lays them on a table.
class LayPosition {
  const LayPosition(this.rect, this.turns);
  final Rect rect; // fractional
  final double turns; // fraction of a full turn
}

LayPosition layFor(Slot s, {bool hasDress = false}) => switch (s) {
      Slot.outer => const LayPosition(Rect.fromLTWH(0.02, 0.04, 0.50, 0.50), -0.012),
      Slot.top => const LayPosition(Rect.fromLTWH(0.34, 0.02, 0.44, 0.38), 0.008),
      Slot.bottom => const LayPosition(Rect.fromLTWH(0.33, 0.36, 0.30, 0.58), -0.006),
      Slot.onePiece => const LayPosition(Rect.fromLTWH(0.30, 0.04, 0.40, 0.84), 0.004),
      Slot.shoes => const LayPosition(Rect.fromLTWH(0.66, 0.66, 0.28, 0.30), 0.02),
      Slot.bag => const LayPosition(Rect.fromLTWH(0.64, 0.36, 0.33, 0.28), -0.015),
    };

/// Paint order: bottom layers first.
const slotOrder = [Slot.bottom, Slot.onePiece, Slot.top, Slot.outer, Slot.bag, Slot.shoes];

// ---------------------------------------------------------------------------
// Paths
// ---------------------------------------------------------------------------

Path garmentPath(Cut cut, Size s) {
  final w = s.width, h = s.height;
  Offset p(double x, double y) => Offset(x * w, y * h);
  final path = Path();
  void poly(List<Offset> pts) {
    path.moveTo(pts.first.dx, pts.first.dy);
    for (final o in pts.skip(1)) {
      path.lineTo(o.dx, o.dy);
    }
    path.close();
  }

  switch (cut) {
    case Cut.tee:
      path.moveTo(p(0.38, 0.04).dx, p(0.38, 0.04).dy);
      path.quadraticBezierTo(p(0.5, 0.16).dx, p(0.5, 0.16).dy, p(0.62, 0.04).dx, p(0.62, 0.04).dy);
      for (final o in [p(0.80, 0.09), p(1.0, 0.32), p(0.86, 0.43), p(0.79, 0.33), p(0.80, 0.98), p(0.20, 0.98), p(0.21, 0.33), p(0.14, 0.43), p(0.0, 0.32), p(0.20, 0.09)]) {
        path.lineTo(o.dx, o.dy);
      }
      path.close();
    case Cut.shirt:
      path.moveTo(p(0.40, 0.03).dx, p(0.40, 0.03).dy);
      path.quadraticBezierTo(p(0.5, 0.09).dx, p(0.5, 0.09).dy, p(0.60, 0.03).dx, p(0.60, 0.03).dy);
      for (final o in [p(0.80, 0.08), p(0.97, 0.30), p(1.0, 0.86), p(0.88, 0.88), p(0.80, 0.36), p(0.81, 0.99), p(0.19, 0.99), p(0.20, 0.36), p(0.12, 0.88), p(0.0, 0.86), p(0.03, 0.30), p(0.20, 0.08)]) {
        path.lineTo(o.dx, o.dy);
      }
      path.close();
    case Cut.blazer:
      poly([p(0.36, 0.02), p(0.64, 0.02), p(0.84, 0.07), p(0.97, 0.22), p(1.0, 0.84), p(0.88, 0.86), p(0.82, 0.34), p(0.82, 1.0), p(0.18, 1.0), p(0.18, 0.34), p(0.12, 0.86), p(0.0, 0.84), p(0.03, 0.22), p(0.16, 0.07)]);
    case Cut.trousers:
      poly([p(0.10, 0.0), p(0.90, 0.0), p(0.98, 1.0), p(0.58, 1.0), p(0.50, 0.30), p(0.42, 1.0), p(0.02, 1.0)]);
    case Cut.skirt:
      path.moveTo(p(0.22, 0.0).dx, p(0.22, 0.0).dy);
      path.lineTo(p(0.78, 0.0).dx, p(0.78, 0.0).dy);
      path.lineTo(p(1.0, 0.97).dx, p(1.0, 0.97).dy);
      path.quadraticBezierTo(p(0.5, 1.03).dx, p(0.5, 1.03).dy, p(0.0, 0.97).dx, p(0.0, 0.97).dy);
      path.close();
    case Cut.dress:
      path.moveTo(p(0.30, 0.0).dx, p(0.30, 0.0).dy);
      for (final o in [p(0.36, 0.0), p(0.42, 0.10), p(0.58, 0.10), p(0.64, 0.0), p(0.70, 0.0), p(0.74, 0.30), p(0.67, 0.40), p(0.98, 0.97)]) {
        path.lineTo(o.dx, o.dy);
      }
      path.quadraticBezierTo(p(0.5, 1.03).dx, p(0.5, 1.03).dy, p(0.02, 0.97).dx, p(0.02, 0.97).dy);
      path.lineTo(p(0.33, 0.40).dx, p(0.33, 0.40).dy);
      path.lineTo(p(0.26, 0.30).dx, p(0.26, 0.30).dy);
      path.close();
    case Cut.loafer:
    case Cut.sneaker:
      final high = cut == Cut.sneaker ? 0.06 : 0.18;
      path.moveTo(p(0.03, 0.92).dx, p(0.03, 0.92).dy);
      path.lineTo(p(0.02, 0.40).dx, p(0.02, 0.40).dy);
      path.quadraticBezierTo(p(0.04, high).dx, p(0.04, high).dy, p(0.18, high + 0.02).dx, p(0.18, high + 0.02).dy);
      path.lineTo(p(0.44, high + 0.06).dx, p(0.44, high + 0.06).dy);
      path.cubicTo(p(0.62, 0.30).dx, p(0.62, 0.30).dy, p(0.96, 0.44).dx, p(0.96, 0.44).dy, p(0.99, 0.74).dx, p(0.99, 0.74).dy);
      path.lineTo(p(0.97, 0.94).dx, p(0.97, 0.94).dy);
      path.close();
    case Cut.bag:
      poly([p(0.10, 0.34), p(0.90, 0.34), p(1.0, 1.0), p(0.0, 1.0)]);
  }
  return path;
}

/// Inner construction lines (seams, folds, placket) — drawn as hairlines.
Path detailPath(Cut cut, Size s) {
  final w = s.width, h = s.height;
  final d = Path();
  void line(double x1, double y1, double x2, double y2) {
    d.moveTo(x1 * w, y1 * h);
    d.lineTo(x2 * w, y2 * h);
  }

  switch (cut) {
    case Cut.shirt:
      line(0.5, 0.09, 0.5, 0.99);
      line(0.40, 0.03, 0.46, 0.14);
      line(0.60, 0.03, 0.54, 0.14);
    case Cut.blazer:
      line(0.36, 0.02, 0.50, 0.46);
      line(0.64, 0.02, 0.50, 0.46);
      line(0.50, 0.46, 0.50, 1.0);
      line(0.24, 0.62, 0.38, 0.62);
    case Cut.trousers:
      line(0.10, 0.07, 0.90, 0.07);
      line(0.27, 0.10, 0.22, 1.0);
      line(0.73, 0.10, 0.78, 1.0);
    case Cut.skirt:
      for (var i = 1; i < 7; i++) {
        final x = 0.22 + i * 0.08;
        line(x, 0.04, 0.5 + (x - 0.5) * 1.8, 0.98);
      }
    case Cut.dress:
      line(0.30, 0.38, 0.70, 0.38);
    case Cut.tee:
      line(0.20, 0.92, 0.80, 0.92);
    case Cut.loafer:
      line(0.40, 0.30, 0.66, 0.40);
      line(0.03, 0.86, 0.97, 0.86);
    case Cut.sneaker:
      for (var i = 0; i < 4; i++) {
        line(0.38 + i * 0.06, 0.20 + i * 0.04, 0.46 + i * 0.06, 0.26 + i * 0.04);
      }
      line(0.03, 0.80, 0.98, 0.80);
    case Cut.bag:
      line(0.06, 0.52, 0.94, 0.52);
  }
  return d;
}

Color shade(Color c, double amount) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0)).toColor();
}

/// Paints one garment into [rect] on [canvas]. Shared by widgets, the
/// flat-lay painter and the PictureRecorder used to feed shaders.
void paintGarment(Canvas canvas, Garment g, Rect rect, {double turns = 0, bool selected = false, double lift = 0}) {
  final size = rect.size;
  canvas.save();
  canvas.translate(rect.center.dx, rect.center.dy);
  canvas.rotate(turns * 2 * math.pi);
  canvas.translate(-size.width / 2, -size.height / 2);
  final photo = PhotoBank.photo(g.id);
  if (photo != null) {
    _paintPhoto(canvas, photo, size, selected: selected, lift: lift);
    canvas.restore();
    return;
  }
  final body = garmentPath(g.cut, size);
  if (g.cut == Cut.bag) {
    // Handle: a stroked arc, not part of the filled body.
    canvas.drawArc(
      Rect.fromLTRB(size.width * 0.28, size.height * 0.04, size.width * 0.72, size.height * 0.64),
      math.pi,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.05
        ..strokeCap = StrokeCap.round
        ..color = shade(g.color, -0.08),
    );
  }
  canvas.drawShadow(body, const Color(0xFF000000), 3 + lift * 10, false);
  final fill = Paint()
    ..shader = ui.Gradient.linear(Offset.zero, Offset(size.width * 0.3, size.height), [shade(g.color, 0.05), shade(g.color, -0.06)]);
  canvas.drawPath(body, fill);
  // Edge light so dark garments still read on obsidian.
  canvas.drawPath(
    body,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = shade(g.color, g.color.computeLuminance() < 0.08 ? 0.18 : -0.12).withValues(alpha: 0.9),
  );
  canvas.drawPath(
    detailPath(g.cut, size),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = shade(g.color, g.color.computeLuminance() < 0.1 ? 0.14 : -0.14),
  );
  if (selected) {
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Couture.brassText,
    );
  }
  canvas.restore();
}

void _paintPhoto(Canvas canvas, ui.Image img, Size size, {required bool selected, required double lift}) {
  final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
  final dst = Offset.zero & size;
  // Contact shadow from the photo's own alpha: the piece rests on the table.
  canvas.drawImageRect(
    img,
    src,
    dst.shift(Offset(2 + lift * 4, 5 + lift * 10)),
    Paint()
      ..colorFilter = ColorFilter.mode(Color.fromARGB((90 - lift * 20).round(), 0, 0, 0), BlendMode.srcIn)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 + lift * 7)
      ..filterQuality = FilterQuality.low,
  );
  canvas.drawImageRect(img, src, dst, Paint()..filterQuality = FilterQuality.medium);
  if (selected) {
    // Tailor's corner marks instead of a box: selection without hiding the piece.
    final m = Paint()
      ..color = Couture.brassText
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    final r = dst.inflate(5);
    const k = 12.0;
    for (final (c, dx, dy) in [(r.topLeft, 1.0, 1.0), (r.topRight, -1.0, 1.0), (r.bottomLeft, 1.0, -1.0), (r.bottomRight, -1.0, -1.0)]) {
      canvas.drawLine(c, c + Offset(k * dx, 0), m);
      canvas.drawLine(c, c + Offset(0, k * dy), m);
    }
  }
}

/// A single garment as a widget (sized by its aspect ratio).
class GarmentView extends StatelessWidget {
  const GarmentView(this.garment, {super.key, this.selected = false, this.lift = 0});
  final Garment garment;
  final bool selected;
  final double lift;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: garment.aspect,
        child: CustomPaint(painter: _GarmentPainter(garment, selected, lift)),
      );
}

class _GarmentPainter extends CustomPainter {
  _GarmentPainter(this.g, this.selected, this.lift);
  final Garment g;
  final bool selected;
  final double lift;

  @override
  void paint(Canvas canvas, Size size) => paintGarment(canvas, g, Offset.zero & size, selected: selected, lift: lift);

  @override
  bool hitTest(Offset position) => true;

  @override
  bool shouldRepaint(_GarmentPainter old) => old.g != g || old.selected != selected || old.lift != lift;
}

/// Fit a garment of the given aspect inside a slot rect (centred).
Rect fitInto(Rect slot, double aspect) {
  var w = slot.width, h = w / aspect;
  if (h > slot.height) {
    h = slot.height;
    w = h * aspect;
  }
  return Rect.fromCenter(center: slot.center, width: w, height: h);
}

/// Paints a whole look as a flat lay into [size].
void paintFlatLay(Canvas canvas, Size size, Look look, {Garment? selected}) {
  for (final slot in slotOrder) {
    final g = look.pieces[slot];
    if (g == null) continue;
    final pos = layFor(slot);
    final r = Rect.fromLTWH(pos.rect.left * size.width, pos.rect.top * size.height, pos.rect.width * size.width,
        pos.rect.height * size.height);
    paintGarment(canvas, g, fitInto(r, g.aspect), turns: pos.turns, selected: g == selected);
  }
}

/// Records a look into an image (used as a shader sampler). The caller owns
/// the returned image and must dispose it.
ui.Image renderLookImage(Look look, Size size, {Color background = Couture.deepForest, double pixelRatio = 1}) {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.scale(pixelRatio);
  c.drawRect(Offset.zero & size, Paint()..color = background);
  paintFlatLay(c, size, look);
  final pic = rec.endRecording();
  final img = pic.toImageSync((size.width * pixelRatio).round(), (size.height * pixelRatio).round());
  pic.dispose();
  return img;
}
