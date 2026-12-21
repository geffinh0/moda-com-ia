import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../couture/garments.dart';
import '../couture/lab_kit.dart';
import '../couture/tokens.dart';

/// 05 — Editorial Lab.
/// Question: does an editorial rhythm (asymmetry, type as image, crops,
/// depth, masks) make a look easier to *want* without making it harder to
/// read? And which display face carries it on a phone?
class EditorialLab extends StatefulWidget {
  const EditorialLab({super.key});
  @override
  State<EditorialLab> createState() => _EditorialLabState();
}

class _EditorialLabState extends State<EditorialLab> {
  final _scroll = ScrollController();
  String _family = CoutureFonts.didone;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LabFrame(
      number: '05',
      title: 'Editorial Lab',
      question: 'Ritmo editorial deixa o look mais desejável sem ficar mais difícil de ler? Qual serifa aguenta o celular?',
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              for (final (label, fam) in [
                ('Bodoni Moda', CoutureFonts.didone),
                ('Instrument Serif', CoutureFonts.instrument),
                ('Cormorant', CoutureFonts.cormorant),
              ])
                LabAction(label, active: _family == fam, onTap: () => setState(() => _family = fam)),
            ]),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              final h = math.max(520.0, c.maxHeight * 0.92);
              return ListView(
                controller: _scroll,
                children: [
                  _Spread(index: 0, height: h, scroll: _scroll, child: (p) => _typeBehind(c.maxWidth, h, p)),
                  _Spread(index: 1, height: h, scroll: _scroll, child: (p) => _archWindow(c.maxWidth, h, p)),
                  _Spread(index: 2, height: h, scroll: _scroll, child: (p) => _cropped(c.maxWidth, h, p)),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  TextStyle _d(double size, {Color color = Couture.bone, bool italic = false}) =>
      didone(size, color: color, italic: italic && _family != CoutureFonts.instrument, family: _family);

  /// A: the look's name is the image; a garment lies across it.
  Widget _typeBehind(double w, double h, double parallax) {
    final look = sampleLooks[0];
    final blazer = look.pieces[Slot.outer]!;
    final shirt = look.pieces[Slot.top]!;
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(
          left: 18,
          top: h * 0.08,
          right: -40, // intentionally runs off the page
          child: ExcludeSemantics(
            child: Text('Reunião\ncom sol', style: _d(w * 0.21, color: Couture.bone).copyWith(height: 0.9), softWrap: false),
          ),
        ),
        Positioned(
          left: w * 0.38,
          top: h * 0.16 + parallax * 0.25,
          width: w * 0.44,
          child: Transform.rotate(angle: -0.08, child: GarmentView(shirt)),
        ),
        Positioned(
          left: w * 0.10,
          top: h * 0.30 + parallax * 0.12,
          width: w * 0.52,
          child: Transform.rotate(angle: 0.05, child: GarmentView(blazer)),
        ),
        // Spine: the date runs up the left edge.
        Positioned(
          left: 0,
          bottom: 24,
          child: RotatedBox(
            quarterTurns: 3,
            child: Text('segunda-feira, 21 de dezembro', style: sans(11, color: Couture.taupe, weight: FontWeight.w600)),
          ),
        ),
        Positioned(
          right: 18,
          bottom: 28,
          width: w * 0.46,
          child: Semantics(
            label: look.semanticsLabel,
            child: Text(look.reason, style: sans(13.5, color: Couture.stone, height: 1.45)),
          ),
        ),
      ],
    );
  }

  /// B: narrow text column + an arch-shaped window holding the flat lay.
  Widget _archWindow(double w, double h, double parallax) {
    final look = sampleLooks[1];
    return Stack(
      children: [
        Positioned(
          right: 14,
          top: h * 0.04,
          width: w * 0.64,
          height: h * 0.78,
          child: ClipPath(
            clipper: _ArchClipper(),
            child: ColoredBox(
              color: Couture.deepForest,
              child: Transform.translate(
                offset: Offset(0, parallax * 0.15),
                child: Semantics(
                  label: look.semanticsLabel,
                  child: CustomPaint(painter: _FlatLayPainter(look), size: Size.infinite),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 18,
          top: h * 0.10,
          width: w * 0.28,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final g in look.pieces.values) ...[
                Text(g.name, style: sans(13, color: Couture.bone, weight: FontWeight.w600, height: 1.2)),
                Text('usada ${g.timesWorn}x', style: sans(11.5, color: Couture.stone)),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
        Positioned(
          left: 18,
          right: 18,
          bottom: h * 0.06,
          child: Text(look.name, style: _d(w * 0.13, italic: true)),
        ),
      ],
    );
  }

  /// C: the dress is cropped by the page edge — the crop is the composition.
  Widget _cropped(double w, double h, double parallax) {
    final look = sampleLooks[2];
    final dress = look.pieces[Slot.onePiece]!;
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(
          left: w * 0.02,
          top: h * 0.10 + parallax * 0.2,
          width: w * 0.78,
          child: Semantics(label: look.semanticsLabel, child: GarmentView(dress)),
        ),
        Positioned(
          right: 6,
          top: h * 0.06,
          bottom: h * 0.06,
          child: RotatedBox(
            quarterTurns: 1,
            child: Text(look.name, style: _d(math.min(w * 0.12, 54))),
          ),
        ),
        Positioned(
          left: 18,
          top: 14,
          width: w * 0.62,
          child: Text('“${look.reason}”', style: _d(18, italic: true, color: Couture.stone).copyWith(height: 1.25)),
        ),
      ],
    );
  }
}

class _Spread extends StatelessWidget {
  const _Spread({required this.index, required this.height, required this.scroll, required this.child});
  final int index;
  final double height;
  final ScrollController scroll;
  final Widget Function(double parallax) child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: AnimatedBuilder(
        animation: scroll,
        builder: (context, _) {
          final offset = scroll.hasClients ? scroll.offset : 0.0;
          final local = CoutureMotion.reduced(context) ? 0.0 : (offset - index * height);
          return child(local);
        },
      ),
    );
  }
}

class _ArchClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final r = size.width / 2;
    return Path()
      ..moveTo(0, size.height)
      ..lineTo(0, r)
      ..arcToPoint(Offset(size.width, r), radius: Radius.circular(r))
      ..lineTo(size.width, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_ArchClipper old) => false;
}

class _FlatLayPainter extends CustomPainter {
  _FlatLayPainter(this.look);
  final Look look;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width * 0.05, size.height * 0.22);
    paintFlatLay(canvas, Size(size.width * 0.9, size.height * 0.72), look);
  }

  @override
  bool shouldRepaint(_FlatLayPainter old) => old.look != look;
}
