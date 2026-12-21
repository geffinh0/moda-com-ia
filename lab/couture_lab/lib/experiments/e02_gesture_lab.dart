import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../couture/garments.dart';
import '../couture/lab_kit.dart';
import '../couture/photos.dart';
import '../couture/tokens.dart';

/// 02 — Gesture Lab: the cutting table.
/// Question: is direct manipulation (drag, pinch, rotate, throw, drop on the
/// look) clearer than buttons for composing a look — and can every gesture
/// have an equivalent tap/semantic path?
class GestureLab extends StatefulWidget {
  const GestureLab({super.key});
  @override
  State<GestureLab> createState() => _GestureLabState();
}

class _Piece {
  _Piece(this.g, this.pos);
  final Garment g;
  Offset pos; // centre, px
  double scale = 1;
  double angle = 0;
  Offset velocity = Offset.zero;
  // Settle animation towards a slot.
  Offset? from, to;
  Duration? t0;
  bool inLook = false;
}

class _GestureLabState extends State<GestureLab> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _now = Duration.zero;
  Duration _last = Duration.zero;
  final List<_Piece> _pieces = [];
  _Piece? _selected;
  Size _size = Size.zero;
  double _startScale = 1, _startAngle = 0;
  String _status = 'Arraste uma peça da mesa para o look.';

  Rect get _lookRect => Rect.fromLTWH(16, 8, _size.width - 32, _size.height * 0.56);

  double _baseWidth(_Piece p) => math.min(_size.width, _size.height) * 0.22;
  Size _pieceSize(_Piece p) {
    var w = _baseWidth(p) * p.scale;
    var h = w / p.g.aspect;
    final maxH = _size.height * 0.17 * p.scale;
    if (h > maxH) {
      h = maxH;
      w = h * p.g.aspect;
    }
    return Size(w, h);
  }

  void _layout(Size size) {
    if (_size == size) return;
    final first = _pieces.isEmpty;
    _size = size;
    if (first) {
      const ids = ['camisa', 'trico', 'jeans', 'alfaiataria', 'blazer', 'mocassim', 'tenis', 'bolsa'];
      for (var i = 0; i < ids.length; i++) {
        final col = i % 4, row = i ~/ 4;
        _pieces.add(_Piece(byId(ids[i]), Offset(size.width * (0.13 + col * 0.245), size.height * (0.70 + row * 0.16))));
      }
    }
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _now = elapsed;
    var active = false;
    for (final p in _pieces) {
      if (p.to != null) {
        final t = ((elapsed - p.t0!).inMilliseconds / CoutureMotion.settle.inMilliseconds).clamp(0.0, 1.0);
        p.pos = Offset.lerp(p.from, p.to, Curves.easeOutBack.transform(t))!;
        if (t >= 1) {
          p.to = null;
        } else {
          active = true;
        }
      } else if (p.velocity.distance > 30) {
        p.pos += p.velocity * dt;
        p.velocity *= math.pow(0.015, dt).toDouble(); // friction
        p.pos = Offset(p.pos.dx.clamp(20, _size.width - 20), p.pos.dy.clamp(20, _size.height - 20));
        active = true;
      } else if (p.velocity != Offset.zero) {
        p.velocity = Offset.zero;
        _land(p);
        active = active || p.to != null;
      }
    }
    setState(() {});
    if (!active) {
      _ticker.stop();
      _last = Duration.zero;
    }
  }

  void _run() {
    if (!_ticker.isActive) _ticker.start();
  }

  Offset _slotCentre(Garment g) {
    final pos = layFor(g.slot);
    final r = _lookRect;
    return Offset(r.left + (pos.rect.center.dx) * r.width, r.top + (pos.rect.center.dy) * r.height);
  }

  void _moveTo(_Piece p, Offset target) {
    if (CoutureMotion.reduced(context)) {
      p.pos = target;
      p.to = null;
      return;
    }
    p.from = p.pos;
    p.to = target;
    p.t0 = _ticker.isActive ? _now : Duration.zero;
    _run();
  }

  /// Decide where a released piece belongs.
  void _land(_Piece p) {
    final wasIn = p.inLook;
    p.inLook = _lookRect.contains(p.pos);
    if (p.inLook) {
      // One piece per slot: a dress clears top+bottom; tops/bottoms clear a dress.
      for (final other in _pieces.where((o) => o != p && o.inLook)) {
        final clash = other.g.slot == p.g.slot ||
            (p.g.slot == Slot.onePiece && (other.g.slot == Slot.top || other.g.slot == Slot.bottom)) ||
            (other.g.slot == Slot.onePiece && (p.g.slot == Slot.top || p.g.slot == Slot.bottom));
        if (clash) {
          other.inLook = false;
          _moveTo(other, Offset(other.pos.dx, _size.height * 0.78));
          _status = '${p.g.name} entrou; ${other.g.name} voltou para a mesa.';
        }
      }
      p.scale = 1;
      p.angle = layFor(p.g.slot).turns * 2 * math.pi;
      _moveTo(p, _slotCentre(p.g));
      if (!_status.startsWith(p.g.name)) _status = '${p.g.name} no look.';
    } else if (wasIn) {
      _status = '${p.g.name} voltou para a mesa.';
    }
  }

  void _bringToFront(_Piece p) {
    _pieces
      ..remove(p)
      ..add(p);
  }

  // ----- tap / semantic alternatives -----
  void _toggleLook(_Piece p) {
    setState(() {
      if (p.inLook) {
        p.inLook = false;
        _moveTo(p, Offset(_size.width * 0.5, _size.height * 0.80));
        _status = '${p.g.name} voltou para a mesa.';
      } else {
        p.pos = _slotCentre(p.g);
        _land(p);
      }
    });
  }

  void _resize(_Piece p, double factor) => setState(() => p.scale = (p.scale * factor).clamp(0.6, 1.8));

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sel = _selected;
    final inLook = _pieces.where((p) => p.inLook).map((p) => p.g.name).toList();
    return LabFrame(
      number: '02',
      title: 'Gesture Lab',
      question: 'Montar o look com as mãos é mais claro que com botões? Todo gesto tem caminho por toque?',
      showMeter: true,
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              _layout(c.biggest);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: CustomPaint(painter: _TablePainter(_lookRect, inLook.isEmpty))),
                  Positioned(
                    left: _lookRect.left + 12,
                    top: _lookRect.top + 8,
                    child: ExcludeSemantics(
                      child: Text(inLook.isEmpty ? 'look' : 'look  ${inLook.length} peças',
                          style: didone(22, italic: true, color: Couture.brassText)),
                    ),
                  ),
                  for (final p in _pieces) _pieceWidget(p),
                ],
              );
            }),
          ),
          _Toolbar(
            status: _status,
            selected: sel,
            inLook: sel?.inLook ?? false,
            onLook: sel == null ? null : () => _toggleLook(sel),
            onFront: sel == null ? null : () => setState(() => _bringToFront(sel)),
            onBigger: sel == null ? null : () => _resize(sel, 1.15),
            onSmaller: sel == null ? null : () => _resize(sel, 1 / 1.15),
          ),
        ],
      ),
    );
  }

  Widget _pieceWidget(_Piece p) {
    final s = _pieceSize(p);
    final selected = p == _selected;
    return Positioned(
      left: p.pos.dx - s.width / 2,
      top: p.pos.dy - s.height / 2,
      width: s.width,
      height: s.height,
      child: Semantics(
        label: '${p.g.name}, ${p.inLook ? 'no look' : 'na mesa'}',
        selected: selected,
        button: true,
        onTap: () => setState(() => _selected = p),
        customSemanticsActions: {
          CustomSemanticsAction(label: p.inLook ? 'Devolver à mesa' : 'Levar ao look'): () => _toggleLook(p),
          const CustomSemanticsAction(label: 'Aumentar'): () => _resize(p, 1.15),
          const CustomSemanticsAction(label: 'Diminuir'): () => _resize(p, 1 / 1.15),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _selected = p),
          onLongPress: () => setState(() {
            _bringToFront(p);
            _selected = p;
            _status = '${p.g.name} por cima.';
          }),
          onScaleStart: (d) {
            p.to = null;
            p.velocity = Offset.zero;
            _startScale = p.scale;
            _startAngle = p.angle;
            setState(() {
              _selected = p;
              _bringToFront(p);
            });
          },
          onScaleUpdate: (d) => setState(() {
            p.pos += d.focalPointDelta;
            if (d.pointerCount > 1) {
              p.scale = (_startScale * d.scale).clamp(0.6, 1.8);
              p.angle = _startAngle + d.rotation;
            }
          }),
          onScaleEnd: (d) {
            final v = d.velocity.pixelsPerSecond;
            if (v.distance > 300 && !CoutureMotion.reduced(context)) {
              p.velocity = v;
              _run();
            } else {
              setState(() => _land(p));
            }
          },
          child: Transform.rotate(
            angle: p.angle,
            child: GarmentView(p.g, selected: selected, lift: selected ? 1 : 0),
          ),
        ),
      ),
    );
  }
}

class _TablePainter extends CustomPainter {
  _TablePainter(this.look, this.empty);
  final Rect look;
  final bool empty;

  @override
  void paint(Canvas canvas, Size size) {
    // The look area: a chalk-dashed rectangle on obsidian, like a marked-out
    // area on a cutting table.
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Couture.brass.withValues(alpha: 0.8);
    // The bench is a real walnut table top (CC0 scan), darkened to sit
    // under the identity; the look area is marked out on it in chalk.
    canvas.drawRect(Offset.zero & size, texturePaint('black_walnut_veneer_01', scale: 0.8));
    canvas.drawRect(Offset.zero & size, Paint()..color = Couture.obsidian.withValues(alpha: 0.55));
    final rr = RRect.fromRectAndRadius(look, const Radius.circular(4));
    canvas.drawRRect(rr, Paint()..color = Couture.darkSurface.withValues(alpha: 0.82));
    for (final m in (Path()..addRRect(rr)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
    // Table ruler along the bottom edge.
    final tick = Paint()
      ..color = Couture.taupe
      ..strokeWidth = 1;
    for (var x = 16.0, i = 0; x < size.width - 16; x += 8, i++) {
      canvas.drawLine(Offset(x, size.height - 2), Offset(x, size.height - (i % 5 == 0 ? 10 : 5)), tick);
    }
  }

  @override
  bool shouldRepaint(_TablePainter old) => old.look != look || old.empty != empty;
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.status,
    required this.selected,
    required this.inLook,
    required this.onLook,
    required this.onFront,
    required this.onBigger,
    required this.onSmaller,
  });
  final String status;
  final _Piece? selected;
  final bool inLook;
  final VoidCallback? onLook, onFront, onBigger, onSmaller;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Couture.darkSurface,
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(status, style: sans(12.5, color: Couture.stone)),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              Text(selected?.g.name ?? 'Toque numa peça', style: sans(13, weight: FontWeight.w700, color: Couture.bone)),
              const SizedBox(width: 8),
              LabAction(inLook ? 'Devolver à mesa' : 'Levar ao look', onTap: onLook),
              LabAction('Por cima', onTap: onFront),
              LabAction('Maior', onTap: onBigger),
              LabAction('Menor', onTap: onSmaller),
            ]),
          ),
        ],
      ),
    );
  }
}
