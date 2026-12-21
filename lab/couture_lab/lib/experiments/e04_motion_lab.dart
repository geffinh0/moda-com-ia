import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../couture/garments.dart';
import '../couture/lab_kit.dart';
import '../couture/tokens.dart';

/// 04 — Motion Lab: the runway.
/// Question: can motion *explain* the recommendation — a look you throw away
/// leaves with physics, the next one is assembled piece by piece (so you see
/// what it's made of), and a tapped piece takes the stage (context change)?
class MotionLab extends StatefulWidget {
  const MotionLab({super.key});
  @override
  State<MotionLab> createState() => _MotionLabState();
}

class _MotionLabState extends State<MotionLab> with TickerProviderStateMixin {
  late final AnimationController _drag = AnimationController.unbounded(vsync: this);
  late final AnimationController _assemble = AnimationController(vsync: this, duration: CoutureMotion.stage * 1.4, value: 1);
  late final AnimationController _focus = AnimationController(vsync: this, duration: CoutureMotion.settle);
  int _index = 0;
  Slot? _focused;
  Slot? _lastFocused;

  static const _spring = SpringDescription(mass: 1, stiffness: 170, damping: 20);

  Look get _look => sampleLooks[_index];
  Look get _next => sampleLooks[(_index + 1) % sampleLooks.length];

  bool get _reduced => CoutureMotion.reduced(context);

  Future<void> _advance(int dir) async {
    if (_focused != null) _unfocus();
    final target = (_index + (dir < 0 ? 1 : sampleLooks.length - 1)) % sampleLooks.length;
    if (_reduced) {
      setState(() => _index = target);
      return;
    }
    await _drag.animateWith(SpringSimulation(_spring, _drag.value, dir * 1.4, dir * 2.0));
    if (!mounted) return;
    setState(() => _index = target);
    _drag.value = 0;
    _assemble.forward(from: 0);
  }

  void _release(DragEndDetails d, double width) {
    final v = d.velocity.pixelsPerSecond.dx / width;
    if (_drag.value.abs() > 0.35 || v.abs() > 1.2) {
      _advance(_drag.value + v * 0.2 < 0 ? -1 : 1);
    } else {
      _drag.animateWith(SpringSimulation(_spring, _drag.value, 0, v));
    }
  }

  void _toggleFocus(Slot s) {
    if (_focused == s) {
      _unfocus();
    } else {
      setState(() {
        _focused = s;
        _lastFocused = s;
      });
      _reduced ? _focus.value = 1 : _focus.forward();
    }
  }

  void _unfocus() {
    setState(() => _focused = null);
    _reduced ? _focus.value = 0 : _focus.reverse();
  }

  @override
  void dispose() {
    _drag.dispose();
    _assemble.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Where a piece enters from during assembly: its "home" in the wardrobe.
  Offset _entry(Slot s) => switch (s) {
        Slot.outer => const Offset(-0.7, -0.1),
        Slot.top => const Offset(0.1, -0.7),
        Slot.bottom => const Offset(-0.2, 0.8),
        Slot.onePiece => const Offset(0, -0.8),
        Slot.shoes => const Offset(0.5, 0.8),
        Slot.bag => const Offset(0.8, 0.1),
      };

  @override
  Widget build(BuildContext context) {
    final focusedPiece = _lastFocused == null ? null : _look.pieces[_lastFocused];
    return LabFrame(
      number: '04',
      title: 'Motion Lab',
      question: 'O movimento explica o look? Jogar fora com física, montar peça a peça, dar o palco a uma peça.',
      showMeter: true,
      child: LayoutBuilder(builder: (context, c) {
        final area = Size(c.maxWidth, c.maxHeight - 132);
        return Column(
          children: [
            SizedBox(
              height: area.height,
              child: GestureDetector(
                onHorizontalDragUpdate: _focused != null ? null : (d) => _drag.value += d.delta.dx / area.width,
                onHorizontalDragEnd: _focused != null ? null : (d) => _release(d, area.width),
                child: AnimatedBuilder(
                  animation: Listenable.merge([_drag, _assemble, _focus]),
                  builder: (context, _) {
                    final x = _drag.value;
                    return Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        // The next look's name slides in from the side the
                        // current one is leaving: context for the gesture.
                        Positioned(
                          left: 20 + (1 - x.abs().clamp(0.0, 1.0)) * 60 * (x < 0 ? 1 : -1),
                          bottom: 8,
                          child: Opacity(
                            opacity: x.abs().clamp(0.0, 1.0),
                            child: Text(x < 0 ? _next.name : sampleLooks[(_index + sampleLooks.length - 1) % sampleLooks.length].name,
                                style: didone(34, italic: true, color: Couture.taupe)),
                          ),
                        ),
                        Transform(
                          alignment: Alignment.bottomCenter,
                          transform: Matrix4.identity()
                            ..translateByDouble(x * area.width, 0, 0, 1)
                            ..rotateZ(x * 0.12),
                          child: SizedBox.fromSize(size: area, child: Stack(children: _pieces(area))),
                        ),
                        if (focusedPiece != null) _detailPanel(area, focusedPiece),
                      ],
                    );
                  },
                ),
              ),
            ),
            SizedBox(
              height: 132,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(_look.name, style: didone(26, color: Couture.bone), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(height: 2),
                    Text(_look.reason, style: sans(12.5, color: Couture.stone), maxLines: 2, overflow: TextOverflow.ellipsis),
                    const Spacer(),
                    Row(children: [
                      LabAction('Anterior', onTap: () => _advance(1)),
                      LabAction('Próximo', onTap: () => _advance(-1)),
                      const SizedBox(width: 8),
                      Flexible(child: Text('ou arraste o look para o lado', style: sans(11, color: Couture.stone), maxLines: 2)),
                    ]),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  List<Widget> _pieces(Size area) {
    final out = <Widget>[];
    final slots = slotOrder.where(_look.pieces.containsKey).toList();
    final hero = Rect.fromLTWH(area.width * 0.04, area.height * 0.06, area.width * 0.55, area.height * 0.80);
    for (var i = 0; i < slots.length; i++) {
      final s = slots[i];
      final g = _look.pieces[s]!;
      final pos = layFor(s);
      final base = fitInto(
          Rect.fromLTWH(pos.rect.left * area.width, pos.rect.top * area.height, pos.rect.width * area.width, pos.rect.height * area.height),
          g.aspect);
      // Staggered assembly.
      final start = i * 0.12;
      final t = Curves.easeOutCubic.transform(((_assemble.value - start) / (1 - start * 1.2)).clamp(0.0, 1.0));
      final entry = _entry(s);
      var rect = base.shift(Offset(entry.dx * area.width, entry.dy * area.height) * (1 - t));
      var turns = pos.turns + (1 - t) * 0.08 * (entry.dx >= 0 ? 1 : -1);
      var opacity = t;
      // Focus: the chosen piece takes the stage, the others step back.
      final f = Curves.easeInOutCubic.transform(_focus.value);
      if (s == _lastFocused) {
        rect = Rect.lerp(rect, fitInto(hero, g.aspect), f)!;
        turns = turns * (1 - f);
      } else if (_lastFocused != null) {
        final away = Rect.fromCenter(
            center: Offset.lerp(base.center, Offset(area.width * 0.85, area.height * 0.9), 0.6)!,
            width: base.width * 0.5,
            height: base.height * 0.5);
        rect = Rect.lerp(rect, away, f)!;
        opacity = opacity * (1 - 0.8 * f);
      }
      out.add(Positioned.fromRect(
        rect: rect,
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Semantics(
            button: true,
            label: _focused == s ? '${g.name}, em destaque. Toque para voltar ao look.' : '${g.name}. Toque para destacar.',
            child: GestureDetector(
              onTap: () => _toggleFocus(s),
              child: Transform.rotate(angle: turns * 2 * math.pi, child: GarmentView(g, lift: s == _focused ? 1 : 0)),
            ),
          ),
        ),
      ));
    }
    return out;
  }

  Widget _detailPanel(Size area, Garment g) {
    final f = Curves.easeOutCubic.transform(_focus.value);
    if (f == 0) return const SizedBox.shrink();
    final appears = sampleLooks.where((l) => l.pieces.values.contains(g)).length;
    return Positioned(
      left: area.width * 0.60 + (1 - f) * 40,
      top: area.height * 0.10,
      right: 16,
      child: Opacity(
        opacity: f,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(g.name, style: didone(24, color: Couture.bone, height: 1.05)),
            const SizedBox(height: 10),
            Container(height: 1, width: 32, color: Couture.brass),
            const SizedBox(height: 10),
            Text('Usada ${g.timesWorn} vezes', style: sans(13, color: Couture.stone)),
            Text('Em $appears ${appears == 1 ? 'look sugerido' : 'looks sugeridos'}', style: sans(13, color: Couture.stone)),
            const SizedBox(height: 8),
            LabAction('Voltar ao look', onTap: _unfocus),
          ],
        ),
      ),
    );
  }
}
