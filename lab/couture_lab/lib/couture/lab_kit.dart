import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Loads each fragment program once per app run. Returns null when the
/// program can't be loaded (unsupported backend, test env), so callers paint
/// their static fallback instead of crashing.
abstract final class ShaderCache {
  static final _programs = <String, Future<ui.FragmentProgram?>>{};

  static Future<ui.FragmentProgram?> load(String name) => _programs.putIfAbsent(name, () async {
        try {
          return await ui.FragmentProgram.fromAsset('shaders/$name.frag');
        } catch (e) {
          debugPrint('Shader $name indisponível: $e');
          return null;
        }
      });
}

/// Rolling average of frame build + raster time, from engine FrameTimings.
/// On web the engine reports fewer timings; the meter then shows "sem dados".
class FrameMeter extends StatefulWidget {
  const FrameMeter({super.key});
  @override
  State<FrameMeter> createState() => _FrameMeterState();
}

class _FrameMeterState extends State<FrameMeter> {
  final _samples = <double>[];
  double? _avg;
  double? _worst;

  void _onTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      _samples.add((t.buildDuration + t.rasterDuration).inMicroseconds / 1000);
    }
    if (_samples.length > 120) _samples.removeRange(0, _samples.length - 120);
    if (!mounted || _samples.isEmpty) return;
    setState(() {
      _avg = _samples.reduce((a, b) => a + b) / _samples.length;
      _worst = _samples.reduce((a, b) => a > b ? a : b);
    });
  }

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _avg == null
        ? 'quadros: sem dados'
        : 'quadro médio ${_avg!.toStringAsFixed(1)} ms\npior ${_worst!.toStringAsFixed(1)} ms';
    return Semantics(
      label: 'Medidor de desempenho: $text',
      child: Text(text, style: sans(10.5, color: Couture.stone, height: 1.3)),
    );
  }
}

/// Shared chrome for every experiment: a back mark, the experiment title and
/// its question. Deliberately not an AppBar: it sits on the composition.
class LabFrame extends StatelessWidget {
  const LabFrame({
    super.key,
    required this.number,
    required this.title,
    required this.question,
    required this.child,
    this.background = Couture.obsidian,
    this.foreground = Couture.bone,
    this.showMeter = false,
  });

  final String number;
  final String title;
  final String question;
  final Widget child;
  final Color background;
  final Color foreground;
  final bool showMeter;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox.square(
                    dimension: coutureMinTouch,
                    child: IconButton(
                      tooltip: 'Voltar ao laboratório',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: CustomPaint(size: const Size(20, 14), painter: _BackMark(foreground)),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text('$number  $title', style: sans(14, weight: FontWeight.w700, color: foreground)),
                          ),
                          const SizedBox(height: 2),
                          Text(question, style: sans(12, color: foreground.withValues(alpha: 0.78), height: 1.3)),
                        ],
                      ),
                    ),
                  ),
                  if (showMeter) const Padding(padding: EdgeInsets.only(top: 8, left: 8), child: FrameMeter()),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// A tailor's-chalk back mark: one stroke and a tick, not a Material arrow.
class _BackMark extends CustomPainter {
  _BackMark(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(size.width, size.height / 2), Offset(0, size.height / 2), p);
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width * 0.35, 0), p);
  }

  @override
  bool shouldRepaint(_BackMark old) => old.color != color;
}

/// Quiet text-button used for tap alternatives inside experiments.
class LabAction extends StatelessWidget {
  const LabAction(this.label, {super.key, required this.onTap, this.color = Couture.bone, this.active = false});
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      child: InkResponse(
        onTap: onTap,
        containedInkWell: true,
        highlightShape: BoxShape.rectangle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: coutureMinTouch, minWidth: coutureMinTouch),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    style: sans(13,
                        weight: active ? FontWeight.w700 : FontWeight.w500,
                        color: onTap == null ? color.withValues(alpha: 0.4) : color)),
                const SizedBox(height: 3),
                AnimatedContainer(
                  duration: CoutureMotion.of(context, CoutureMotion.quick),
                  height: 1.5,
                  width: active ? 18 : 0,
                  color: Couture.brassText,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
