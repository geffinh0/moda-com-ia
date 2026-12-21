import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../couture/garments.dart';
import '../couture/lab_kit.dart';
import '../couture/photos.dart';
import '../couture/tokens.dart';

/// 03 — Shader Lab.
/// Question: which GPU effects say something about clothes (fabric, cut,
/// touch) rather than decorate — and what do they cost?
/// Rules applied: programs cached in ShaderCache; one FragmentShader per
/// surface, reused every frame; one shader surface on screen at a time;
/// static fallback when the program fails or motion is reduced.
class ShaderLab extends StatefulWidget {
  const ShaderLab({super.key});
  @override
  State<ShaderLab> createState() => _ShaderLabState();
}

enum _Mode { fabric, cut, silk }

class _ShaderLabState extends State<ShaderLab> with TickerProviderStateMixin {
  _Mode _mode = _Mode.fabric;
  ui.FragmentProgram? _fabric, _cut, _silk;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    Future.wait([ShaderCache.load('fabric_light'), ShaderCache.load('cut_transition'), ShaderCache.load('silk_ripple')])
        .then((p) {
      if (!mounted) return;
      setState(() {
        _fabric = p[0];
        _cut = p[1];
        _silk = p[2];
        _loaded = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final body = !_loaded
        ? const SizedBox.shrink()
        : switch (_mode) {
            _Mode.fabric => _FabricSurface(program: _fabric, key: const ValueKey('fabric')),
            _Mode.cut => _CutSurface(program: _cut, key: const ValueKey('cut')),
            _Mode.silk => _SilkSurface(program: _silk, key: const ValueKey('silk')),
          };
    return LabFrame(
      number: '03',
      title: 'Shader Lab',
      question: 'Quais efeitos de GPU falam de roupa (tecido, corte, toque) em vez de enfeitar? Quanto custam?',
      showMeter: true,
      child: Column(
        children: [
          Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), child: body)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                LabAction('Tecido', active: _mode == _Mode.fabric, onTap: () => setState(() => _mode = _Mode.fabric)),
                LabAction('Corte', active: _mode == _Mode.cut, onTap: () => setState(() => _mode = _Mode.cut)),
                LabAction('Seda', active: _mode == _Mode.silk, onTap: () => setState(() => _mode = _Mode.silk)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _fallbackNote(ui.FragmentProgram? p, bool reduced) =>
    p == null ? 'Shader indisponível neste renderizador: mostrando versão estática.' : reduced ? 'Movimento reduzido: efeito parado.' : '';

// ---------------------------------------------------------------------------
// Fabric: a real scan (CC0) with relief lit by a light that follows the finger.
// ---------------------------------------------------------------------------
class _FabricSurface extends StatefulWidget {
  const _FabricSurface({super.key, required this.program});
  final ui.FragmentProgram? program;
  @override
  State<_FabricSurface> createState() => _FabricSurfaceState();
}

const _fabrics = [
  ('poly_wool_herringbone', 'Lã espinha de peixe', 'A espinha de peixe aparece quando a luz passa rasante, como na mão.'),
  ('denim_fabric', 'Denim', 'A diagonal da sarja do jeans ganha relevo com a luz.'),
  ('rough_linen', 'Linho cru', 'O fio irregular do linho é o que faz ele parecer linho.'),
];

class _FabricSurfaceState extends State<_FabricSurface> {
  final _light = ValueNotifier<Offset>(const Offset(0.3, 0.25));
  ui.FragmentShader? _shader;
  int _fabric = 0;

  @override
  void initState() {
    super.initState();
    _shader = widget.program?.fragmentShader();
  }

  @override
  void dispose() {
    _shader?.dispose();
    _light.dispose();
    super.dispose();
  }

  void _move(Offset local, Size size) =>
      _light.value = Offset((local.dx / size.width).clamp(0, 1), (local.dy / size.height).clamp(0, 1));

  @override
  Widget build(BuildContext context) {
    final (id, name, note) = _fabrics[_fabric];
    final fallback = _fallbackNote(widget.program, false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            return Semantics(
              label: 'Amostra real de $name. Arraste para mover a luz sobre o tecido.',
              child: GestureDetector(
                onPanDown: (d) => _move(d.localPosition, c.biggest),
                onPanUpdate: (d) => _move(d.localPosition, c.biggest),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: RepaintBoundary(
                    child: CustomPaint(size: c.biggest, painter: _FabricPainter(_shader, id, _light)),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (var i = 0; i < _fabrics.length; i++)
              LabAction(_fabrics[i].$2, active: i == _fabric, onTap: () => setState(() => _fabric = i)),
          ]),
        ),
        Text('$note Escaneado de tecido real (Poly Haven, CC0).', style: sans(12.5, color: Couture.stone, height: 1.35)),
        if (fallback.isNotEmpty) Text(fallback, style: sans(11.5, color: Couture.terracottaText)),
      ],
    );
  }
}

class _FabricPainter extends CustomPainter {
  _FabricPainter(this.shader, this.texture, this.light) : super(repaint: light);
  final ui.FragmentShader? shader;
  final String texture;
  final ValueNotifier<Offset> light;

  @override
  void paint(Canvas canvas, Size size) {
    final img = PhotoBank.texture(texture);
    final s = shader;
    if (s == null || img == null) {
      // Fallback: the scan without relief (or a flat tone if even that failed).
      canvas.drawRect(Offset.zero & size, texturePaint(texture, scale: 0.6));
      return;
    }
    s.getUniformVec2('uSize').set(size.width, size.height);
    s.getUniformVec2('uLight').set(light.value.dx, light.value.dy);
    s.getUniformFloat('uTile').set(img.width * 0.6);
    s.getUniformVec2('uTexSize').set(img.width.toDouble(), img.height.toDouble());
    s.setImageSampler(0, img); // uTex — by index: named samplers throw on web
    canvas.drawRect(Offset.zero & size, Paint()..shader = s);
  }

  @override
  bool shouldRepaint(_FabricPainter old) => old.shader != shader || old.texture != texture;
}

// ---------------------------------------------------------------------------
// Cut: transition between two looks along a rough cutting line.
// ---------------------------------------------------------------------------
class _CutSurface extends StatefulWidget {
  const _CutSurface({super.key, required this.program});
  final ui.FragmentProgram? program;
  @override
  State<_CutSurface> createState() => _CutSurfaceState();
}

class _CutSurfaceState extends State<_CutSurface> with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(vsync: this, duration: CoutureMotion.stage * 1.6);
  ui.FragmentShader? _shader;
  ui.Image? _from, _to;
  Size? _imgSize;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _shader = widget.program?.fragmentShader();
  }

  void _ensureImages(Size size, double dpr) {
    if (_imgSize == size) return;
    _from?.dispose();
    _to?.dispose();
    _imgSize = size;
    // Rendered at reduced resolution: the effect hides the softness and the
    // textures stay small on entry-level devices.
    final ratio = math.min(dpr, 2.0);
    _from = renderLookImage(sampleLooks[_index], size, pixelRatio: ratio);
    _to = renderLookImage(sampleLooks[(_index + 1) % sampleLooks.length], size, pixelRatio: ratio);
  }

  Future<void> _next() async {
    if (_progress.isAnimating) return;
    if (CoutureMotion.reduced(context)) {
      _progress.value = 1;
    } else {
      await _progress.forward(from: 0);
    }
    if (!mounted) return;
    setState(() {
      _index = (_index + 1) % sampleLooks.length;
      _imgSize = null; // re-render pair
      _progress.value = 0;
    });
  }

  @override
  void dispose() {
    _progress.dispose();
    _shader?.dispose();
    _from?.dispose();
    _to?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = sampleLooks[_index];
    final next = sampleLooks[(_index + 1) % sampleLooks.length];
    final note = _fallbackNote(widget.program, false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            _ensureImages(c.biggest, MediaQuery.devicePixelRatioOf(context));
            return Semantics(
              label: 'Look ${current.semanticsLabel}. Próximo: ${next.name}.',
              child: RepaintBoundary(
                child: CustomPaint(size: c.biggest, painter: _CutPainter(_shader, _progress, _from!, _to!)),
              ),
            );
          }),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text('${current.name}\npara ${next.name}', style: didone(20, color: Couture.bone, height: 1.05)),
            ),
            LabAction('Cortar para o próximo', onTap: _next),
          ],
        ),
        if (note.isNotEmpty) Text(note, style: sans(11.5, color: Couture.terracottaText)),
      ],
    );
  }
}

class _CutPainter extends CustomPainter {
  _CutPainter(this.shader, this.progress, this.from, this.to) : super(repaint: progress);
  final ui.FragmentShader? shader;
  final Animation<double> progress;
  final ui.Image from, to;

  @override
  void paint(Canvas canvas, Size size) {
    final dst = Offset.zero & size;
    final s = shader;
    if (s == null) {
      // Fallback: plain cross-fade.
      paintImage(canvas: canvas, rect: dst, image: from, fit: BoxFit.fill);
      paintImage(canvas: canvas, rect: dst, image: to, fit: BoxFit.fill, opacity: progress.value);
      return;
    }
    s.getUniformVec2('uSize').set(size.width, size.height);
    s.getUniformFloat('uProgress').set(progress.value);
    s.getUniformVec4('uEdge').set(0.749, 0.627, 0.435, 1); // brassText
    s.setImageSampler(0, from); // uFrom — by index: named samplers throw on web
    s.setImageSampler(1, to); // uTo
    canvas.drawRect(dst, Paint()..shader = s);
  }

  @override
  bool shouldRepaint(_CutPainter old) => old.from != from || old.to != to || old.shader != shader;
}

// ---------------------------------------------------------------------------
// Silk: touch ripple displacing the look image.
// ---------------------------------------------------------------------------
class _SilkSurface extends StatefulWidget {
  const _SilkSurface({super.key, required this.program});
  final ui.FragmentProgram? program;
  @override
  State<_SilkSurface> createState() => _SilkSurfaceState();
}

class _SilkSurfaceState extends State<_SilkSurface> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _t = ValueNotifier<double>(0);
  Offset _touch = Offset.zero;
  double _amp = 0;
  ui.FragmentShader? _shader;
  ui.Image? _img;
  Size? _imgSize;

  @override
  void initState() {
    super.initState();
    _shader = widget.program?.fragmentShader();
  }

  void _tick(Duration e) {
    final secs = e.inMilliseconds / 1000;
    _amp = 14 * math.exp(-secs * 1.6);
    _t.value = secs;
    if (_amp < 0.2) {
      _amp = 0;
      _ticker.stop();
      _t.value = 0;
    }
  }

  void _ripple(Offset at) {
    if (_shader == null || CoutureMotion.reduced(context)) return;
    _touch = at;
    _ticker.stop();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    _img?.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final note = _fallbackNote(widget.program, CoutureMotion.reduced(context));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            if (_imgSize != c.biggest) {
              _img?.dispose();
              _imgSize = c.biggest;
              _img = renderLookImage(sampleLooks[2], c.biggest,
                  background: Couture.obsidian, pixelRatio: math.min(MediaQuery.devicePixelRatioOf(context), 2.0));
            }
            return Semantics(
              label: 'Look ${sampleLooks[2].semanticsLabel}. Toque para ondular como seda.',
              child: GestureDetector(
                onTapDown: (d) => _ripple(d.localPosition),
                child: RepaintBoundary(
                  child: CustomPaint(size: c.biggest, painter: _SilkPainter(this)),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 8),
        Text('Toque no look: o tecido ondula a partir do dedo e assenta em um segundo.',
            style: sans(12.5, color: Couture.stone, height: 1.35)),
        if (note.isNotEmpty) Text(note, style: sans(11.5, color: Couture.terracottaText)),
      ],
    );
  }
}

class _SilkPainter extends CustomPainter {
  _SilkPainter(this.state) : super(repaint: state._t);
  final _SilkSurfaceState state;

  @override
  void paint(Canvas canvas, Size size) {
    final img = state._img!;
    final s = state._shader;
    if (s == null || state._amp == 0) {
      paintImage(canvas: canvas, rect: Offset.zero & size, image: img, fit: BoxFit.fill);
      return;
    }
    s.getUniformVec2('uSize').set(size.width, size.height);
    s.getUniformVec2('uTouch').set(state._touch.dx, state._touch.dy);
    s.getUniformFloat('uTime').set(state._t.value);
    s.getUniformFloat('uAmp').set(state._amp);
    s.setImageSampler(0, img); // uImage — by index: named samplers throw on web
    canvas.drawRect(Offset.zero & size, Paint()..shader = s);
  }

  @override
  bool shouldRepaint(_SilkPainter old) => true;
}
