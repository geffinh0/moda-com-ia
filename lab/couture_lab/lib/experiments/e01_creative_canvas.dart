import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../couture/garments.dart';
import '../couture/lab_kit.dart';
import '../couture/photos.dart';
import '../couture/tokens.dart';

/// 01 — Creative Canvas.
/// Question: can a single CustomPainter compose a "card of the day" that
/// feels like a stylist's cutting table rather than an app card?
/// Layers: cloth grain (recorded once) → giant date in Bodoni → flat-lay
/// garments → chalk pattern lines (animated draw-on) → a cut-out swatch
/// window (ClipPath) → outline of the date over the garments (depth).
class CreativeCanvasLab extends StatefulWidget {
  const CreativeCanvasLab({super.key});
  @override
  State<CreativeCanvasLab> createState() => _CreativeCanvasLabState();
}

class _CreativeCanvasLabState extends State<CreativeCanvasLab> with SingleTickerProviderStateMixin {
  late final AnimationController _chalk = AnimationController(vsync: this, duration: CoutureMotion.stage * 2);
  bool _pattern = true;
  final _look = sampleLooks.first;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (CoutureMotion.reduced(context)) {
      _chalk.value = _pattern ? 1 : 0;
    } else if (_chalk.value == 0 && _pattern) {
      _chalk.forward();
    }
  }

  void _toggle() {
    setState(() => _pattern = !_pattern);
    if (CoutureMotion.reduced(context)) {
      _chalk.value = _pattern ? 1 : 0;
    } else {
      _pattern ? _chalk.forward() : _chalk.reverse();
    }
  }

  @override
  void dispose() {
    _chalk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LabFrame(
      number: '01',
      title: 'Creative Canvas',
      question: 'Um único Canvas compõe o "cartão do dia" como mesa de corte, não como card?',
      background: Couture.deepForest,
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Semantics(
                label: 'Look do dia, ${_look.semanticsLabel}. 21 de dezembro, 23 graus, chuva fraca às 17h. '
                    '${_pattern ? 'Linhas de molde visíveis.' : 'Linhas de molde ocultas.'}',
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _CardPainter(look: _look, chalk: _chalk),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text('23 °C agora, chuva fraca às 17h.\n${_look.reason}',
                      style: sans(12.5, color: Couture.stone, height: 1.35)),
                ),
                LabAction(_pattern ? 'Ocultar molde' : 'Mostrar molde', onTap: _toggle, active: _pattern),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardPainter extends CustomPainter {
  _CardPainter({required this.look, required this.chalk}) : super(repaint: chalk);
  final Look look;
  final Animation<double> chalk;

  // Text is laid out once per size, never per frame (the chalk animation
  // repaints ~60×/s; TextPainter.layout in paint showed up in the profile).
  static final _text = <String, TextPainter>{};
  static double? _textWidth;
  TextPainter _tp(String key, Size size, InlineSpan Function() span) {
    if (_textWidth != size.width) {
      for (final t in _text.values) {
        t.dispose();
      }
      _text.clear();
      _textWidth = size.width;
    }
    return _text.putIfAbsent(key, () => TextPainter(text: span(), textDirection: TextDirection.ltr)..layout());
  }

  @override
  void paint(Canvas canvas, Size size) {
    final card = RRect.fromRectAndCorners(Offset.zero & size,
        topLeft: const Radius.circular(2), topRight: const Radius.circular(28), bottomLeft: const Radius.circular(28), bottomRight: const Radius.circular(2));
    canvas.save();
    canvas.clipRRect(card);
    // A real walnut cutting table (CC0 scan) under a Deep Forest glaze:
    // the grain reads, the identity colour stays.
    canvas.drawRect(Offset.zero & size, texturePaint('black_walnut_veneer_01', scale: 0.9));
    canvas.drawRect(Offset.zero & size, Paint()..color = Couture.deepForest.withValues(alpha: 0.78));

    // Giant date behind everything.
    final dateSize = size.width * 0.62;
    final date = _tp('date', size,
        () => TextSpan(text: '21', style: didone(dateSize, color: Couture.bone.withValues(alpha: 0.92), weight: FontWeight.w500)));
    final dateOffset = Offset(-size.width * 0.04, size.height * 0.30);
    date.paint(canvas, dateOffset);
    final month = _tp('month', size,
        () => TextSpan(text: 'dezembro', style: didone(size.width * 0.085, italic: true, color: Couture.brassText)));
    month.paint(canvas, Offset(size.width * 0.05, dateOffset.dy + date.height * 0.86));

    // Flat lay on the right two-thirds.
    // Keep the lay close to 4:5 so pieces stay in conversation on tall phones.
    final layW = size.width * 0.80;
    final layH = math.min(size.height * 0.86, layW * 1.3);
    final layRect = Rect.fromLTWH(size.width * 0.18, (size.height - layH) * 0.45, layW, layH);
    canvas.save();
    canvas.translate(layRect.left, layRect.top);
    paintFlatLay(canvas, layRect.size, look);
    canvas.restore();

    // Outline of the date over the garments: the number reads as both
    // behind and in front — a magazine-cover depth trick.
    final outline = _tp('outline', size, () => TextSpan(
        text: '21',
        style: didone(dateSize, weight: FontWeight.w500).copyWith(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..color = Couture.bone.withValues(alpha: 0.55),
        ),
      ),
    );
    outline.paint(canvas, dateOffset);

    _paintChalk(canvas, size, chalk.value);
    _paintSwatch(canvas, size);
    canvas.restore();
  }

  void _paintChalk(Canvas canvas, Size size, double t) {
    if (t <= 0) return;
    final w = size.width, h = size.height;
    final lines = <Path>[
      // A dart curve, like on a bodice pattern.
      Path()
        ..moveTo(w * 0.10, h * 0.12)
        ..cubicTo(w * 0.30, h * 0.02, w * 0.62, h * 0.20, w * 0.92, h * 0.10),
      // Hem line with seam allowance.
      Path()
        ..moveTo(w * 0.06, h * 0.93)
        ..quadraticBezierTo(w * 0.5, h * 0.99, w * 0.94, h * 0.90),
      // Grain line arrow.
      Path()
        ..moveTo(w * 0.12, h * 0.20)
        ..lineTo(w * 0.12, h * 0.58),
    ];
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = Couture.brass.withValues(alpha: 0.95);
    for (final path in lines) {
      for (final m in path.computeMetrics()) {
        canvas.drawPath(m.extractPath(0, m.length * t), p);
        // Seam allowance: dashed parallel 6 px inside, appears after the line.
        final dashT = ((t - 0.4) / 0.6).clamp(0.0, 1.0);
        for (var d = 0.0; d < m.length * dashT; d += 9) {
          final tan = m.getTangentForOffset(d);
          if (tan == null) continue;
          final n = Offset(-tan.vector.dy, tan.vector.dx) * 6;
          final tan2 = m.getTangentForOffset(math.min(d + 4, m.length));
          if (tan2 == null) continue;
          canvas.drawLine(tan.position + n, tan2.position + n, p..strokeWidth = 0.8);
        }
        p.strokeWidth = 1.2;
      }
    }
    // Grain-line arrow heads + measurement tick.
    final a = Paint()
      ..color = Couture.brass.withValues(alpha: t)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(w * 0.12, h * 0.20), Offset(w * 0.10, h * 0.23), a);
    canvas.drawLine(Offset(w * 0.12, h * 0.20), Offset(w * 0.14, h * 0.23), a);
    final label = TextPainter(
      text: TextSpan(text: 'fio', style: sans(10, color: Couture.brassText.withValues(alpha: t), weight: FontWeight.w600)),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(w * 0.12 - 14, h * 0.42);
    canvas.rotate(-math.pi / 2);
    label.paint(canvas, Offset.zero);
    canvas.restore();
  }

  void _paintSwatch(Canvas canvas, Size size) {
    // Circular window cut into the card showing the fabric up close.
    final r = size.shortestSide * 0.11;
    final c = Offset(size.width * 0.16, size.height * 0.82);
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    canvas.drawRect(Rect.fromCircle(center: c, radius: r), texturePaint('poly_wool_herringbone', scale: 1.1));
    canvas.restore();
    canvas.drawCircle(c, r + 3, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Couture.bone.withValues(alpha: 0.7));
    final t = _tp('swatch', size, () => TextSpan(text: 'lã espinha de peixe', style: sans(10.5, color: Couture.bone, weight: FontWeight.w600)));
    t.paint(canvas, c + Offset(r + 8, -t.height / 2));
  }

  @override
  bool shouldRepaint(_CardPainter old) => old.look != look;
}
