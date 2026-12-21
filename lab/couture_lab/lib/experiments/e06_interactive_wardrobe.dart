import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../couture/garments.dart';
import '../couture/lab_kit.dart';
import '../couture/photos.dart';
import '../couture/tokens.dart';

/// 06 — Interactive Wardrobe: the atelier.
/// Question: is "look on the table, wardrobe on the rail" a better model for
/// Hoje + Guarda-roupa than a card and a grid? Swapping a piece should
/// transform the composition in place; every drag has a tap path.
class InteractiveWardrobeLab extends StatefulWidget {
  const InteractiveWardrobeLab({super.key});
  @override
  State<InteractiveWardrobeLab> createState() => _InteractiveWardrobeLabState();
}

class _InteractiveWardrobeLabState extends State<InteractiveWardrobeLab> {
  Look _look = sampleLooks.first;
  Slot? _focus;
  Garment? _incoming; // piece hovering over the table during a drag
  String _status = 'Toque numa peça do look para ver alternativas, ou arraste da arara.';

  void _swap(Garment g) {
    final out = _look.pieces[g.slot];
    setState(() {
      _look = _look.swap(g);
      _incoming = null;
      _focus = g.slot;
      _status = out == null || out == g ? '${g.name} no look.' : '${g.name} no lugar de ${out.name}.';
    });
  }

  /// Other looks that keep the focused piece — "what else goes with this?".
  List<Look> _combosWith(Garment g) {
    final tops = wardrobe.where((x) => x.slot == Slot.top);
    final bottoms = wardrobe.where((x) => x.slot == Slot.bottom);
    final shoes = wardrobe.where((x) => x.slot == Slot.shoes);
    final out = <Look>[];
    for (final t in tops) {
      for (final b in bottoms) {
        for (final s in shoes) {
          final pieces = {Slot.top: t, Slot.bottom: b, Slot.shoes: s};
          if (!pieces.values.contains(g)) continue;
          final l = Look('Combinação', pieces);
          if (pieces.values.every(_look.pieces.values.contains)) continue;
          out.add(l);
        }
      }
    }
    if (g.slot == Slot.onePiece || g.slot == Slot.outer || g.slot == Slot.bag) {
      for (final s in shoes) {
        out.add(_look.swap(s));
      }
    }
    return out.take(3).toList();
  }

  int get _combinationCount {
    int n(Slot s) => wardrobe.where((x) => x.slot == s).length;
    return (n(Slot.top) * n(Slot.bottom) + n(Slot.onePiece)) * n(Slot.shoes) * (n(Slot.outer) + 1) * (n(Slot.bag) + 1);
  }

  @override
  Widget build(BuildContext context) {
    final focusGarment = _focus == null ? null : _look.pieces[_focus];
    final combos = focusGarment == null ? <Look>[] : _combosWith(focusGarment);
    return LabFrame(
      number: '06',
      title: 'Interactive Wardrobe',
      question: 'Look na mesa e guarda-roupa na arara é melhor que card + grade? Trocar uma peça transforma a composição.',
      background: Couture.deepForest,
      child: Column(
        children: [
          Expanded(
            child: DecoratedBox(
              // Real closet photo, blurred + darkened offline (no runtime blur).
              decoration: const BoxDecoration(
                image: DecorationImage(image: AssetImage('assets/photos/closet_fundo.webp'), fit: BoxFit.cover),
              ),
              child: _table(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Semantics(
              liveRegion: true,
              child: Text(_status, style: sans(12.5, color: Couture.stone), maxLines: 2),
            ),
          ),
          if (focusGarment != null && combos.isNotEmpty) _combos(focusGarment, combos),
          _rail(),
        ],
      ),
    );
  }

  Widget _table() {
    return DragTarget<Garment>(
      onWillAcceptWithDetails: (d) {
        setState(() => _incoming = d.data);
        return true;
      },
      onLeave: (_) => setState(() => _incoming = null),
      onAcceptWithDetails: (d) => _swap(d.data),
      builder: (context, candidate, rejected) {
        return LayoutBuilder(builder: (context, c) {
          final size = Size(c.maxWidth - 24, c.maxHeight - 8);
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: _SlotHintPainter(_incoming?.slot))),
                Positioned(
                  left: 4,
                  bottom: 0,
                  child: ExcludeSemantics(
                    child: Text('$_combinationCount combinações\npossíveis no seu armário',
                        style: sans(11, color: Couture.stone, height: 1.3)),
                  ),
                ),
                for (final slot in slotOrder)
                  if (_look.pieces[slot] case final g?) _placed(slot, g, size),
              ],
            ),
          );
        });
      },
    );
  }

  Widget _placed(Slot slot, Garment g, Size size) {
    final pos = layFor(slot);
    final r = fitInto(
        Rect.fromLTWH(pos.rect.left * size.width, pos.rect.top * size.height, pos.rect.width * size.width, pos.rect.height * size.height),
        g.aspect);
    return Positioned.fromRect(
      rect: r,
      child: AnimatedSwitcher(
        duration: CoutureMotion.of(context, CoutureMotion.settle),
        switchInCurve: CoutureMotion.enter,
        switchOutCurve: CoutureMotion.exit,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(scale: Tween(begin: 0.86, end: 1.0).animate(a), child: child),
        ),
        child: Semantics(
          key: ValueKey(g.id),
          button: true,
          selected: _focus == slot,
          label: '${slot.label}: ${g.name}. Toque para ver alternativas.',
          child: GestureDetector(
            onTap: () => setState(() {
              _focus = _focus == slot ? null : slot;
              _status = _focus == null ? 'Arara completa.' : 'Alternativas para ${slot.label.toLowerCase()} na arara.';
            }),
            child: Transform.rotate(angle: pos.turns * 2 * math.pi, child: GarmentView(g, selected: _focus == slot)),
          ),
        ),
      ),
    );
  }

  Widget _combos(Garment g, List<Look> combos) {
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          SizedBox(
            width: 92,
            child: Center(
              child: Text('Também\ncom ${g.name.split(' ').first.toLowerCase()}',
                  style: didone(15, italic: true, color: Couture.brassText, height: 1.1)),
            ),
          ),
          for (final l in combos)
            Semantics(
              button: true,
              label: 'Usar combinação: ${l.pieces.values.map((x) => x.name).join(', ')}',
              child: GestureDetector(
                onTap: () => setState(() {
                  _look = Look(_look.name, l.pieces, reason: _look.reason);
                  _status = 'Combinação aplicada.';
                }),
                child: Container(
                  width: 84,
                  margin: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
                  decoration: BoxDecoration(
                    color: Couture.obsidian.withValues(alpha: 0.35),
                    border: Border.all(color: Couture.brass.withValues(alpha: 0.5), width: 0.8),
                  ),
                  child: CustomPaint(painter: _MiniLayPainter(l)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _rail() {
    final items = _focus == null ? wardrobe : [...wardrobe.where((g) => g.slot == _focus), ...wardrobe.where((g) => g.slot != _focus)];
    return Container(
      height: 168,
      color: Couture.obsidian,
      child: Stack(
        children: [
          // Chrome rail bar.
          Positioned(
            left: 0,
            right: 0,
            top: 12,
            child: Container(
              height: 4,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFE4E2DC), Color(0xFF8E8C86), Color(0xFF55544F)],
                ),
              ),
            ),
          ),
          // Walnut shelf for shoes and bags (CC0 scan).
          Positioned(
            left: 0,
            right: 0,
            top: 120,
            height: 10,
            child: CustomPaint(painter: _ShelfPainter()),
          ),
          ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final g = items[i];
              final inLook = _look.pieces.values.contains(g);
              final dim = _focus != null && g.slot != _focus;
              final tile = _RailItem(g: g, inLook: inLook, dim: dim);
              return Semantics(
                button: true,
                label: '${g.name}${inLook ? ', já no look' : ''}. Toque para colocar no look.',
                child: GestureDetector(
                  onTap: inLook ? null : () => _swap(g),
                  child: Draggable<Garment>(
                    data: g,
                    affinity: Axis.vertical, // horizontal drags keep scrolling the rail
                    feedback: SizedBox(width: 110, child: GarmentView(g, lift: 1)),
                    childWhenDragging: Opacity(opacity: 0.25, child: tile),
                    onDragEnd: (_) => setState(() => _incoming = null),
                    child: tile,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({required this.g, required this.inLook, required this.dim});
  final Garment g;
  final bool inLook, dim;

  bool get _onShelf => g.slot == Slot.shoes || g.slot == Slot.bag;

  @override
  Widget build(BuildContext context) {
    final Widget piece;
    if (_onShelf) {
      piece = Align(
        alignment: Alignment.bottomCenter,
        child: Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 0), child: SizedBox(height: 64, child: GarmentView(g))),
      );
    } else if (g.hasHanger) {
      // Photographed on its own hanger: it hangs straight from the rail.
      piece = Align(
        alignment: Alignment.topCenter,
        child: Padding(padding: const EdgeInsets.only(top: 6), child: SizedBox(height: 104, child: GarmentView(g))),
      );
    } else {
      // Folded over a real wooden hanger.
      piece = Stack(
        alignment: Alignment.topCenter,
        children: [
          Padding(padding: const EdgeInsets.only(top: 30), child: SizedBox(height: 78, child: GarmentView(g))),
          const Positioned(
            top: 4,
            child: SizedBox(width: 62, child: Image(image: AssetImage('assets/photos/cabide.webp'), fit: BoxFit.contain)),
          ),
        ],
      );
    }
    return AnimatedOpacity(
      duration: CoutureMotion.of(context, CoutureMotion.quick),
      opacity: dim ? 0.35 : 1,
      child: SizedBox(
        width: 96,
        child: Column(
          children: [
            SizedBox(height: 120, child: piece),
            const SizedBox(height: 14),
            Text(g.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: sans(10.5, color: inLook ? Couture.brassText : Couture.stone, weight: inLook ? FontWeight.w700 : FontWeight.w500, height: 1.15)),
          ],
        ),
      ),
    );
  }
}

class _ShelfPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, texturePaint('black_walnut_veneer_01', scale: 0.5));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 1.5), Paint()..color = const Color(0x55FFFFFF));
  }

  @override
  bool shouldRepaint(_ShelfPainter old) => false;
}

class _SlotHintPainter extends CustomPainter {
  _SlotHintPainter(this.slot);
  final Slot? slot;
  @override
  void paint(Canvas canvas, Size size) {
    final s = slot;
    if (s == null) return;
    final r = layFor(s).rect;
    final rect = Rect.fromLTWH(r.left * size.width, r.top * size.height, r.width * size.width, r.height * size.height);
    final p = Paint()
      ..color = Couture.brassText
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    for (final m in (Path()..addRect(rect)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 4), p);
      }
    }
  }

  @override
  bool shouldRepaint(_SlotHintPainter old) => old.slot != slot;
}

class _MiniLayPainter extends CustomPainter {
  _MiniLayPainter(this.look);
  final Look look;
  @override
  void paint(Canvas canvas, Size size) => paintFlatLay(canvas, size, look);
  @override
  bool shouldRepaint(_MiniLayPainter old) => old.look != look;
}
