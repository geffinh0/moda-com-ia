import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/components/cutting_table.dart';
import '../../design/tokens.dart';

/// Descobrir as a magazine issue about the user's own wardrobe: the number of
/// combinations as the cover figure, the tools as features, the pieces that
/// rest too long and the gaps as short columns, saved looks as small tables.
class DiscoverScreen extends ConsumerWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insights = ref.watch(insightsProvider);
    final color = ref.watch(latestColorProvider).value;
    final saved = ref.watch(savedOutfitsProvider).value;
    final palette = Map<String, dynamic>.from(color?['palette'] ?? {});
    final swatches = [
      for (final key in ['destaques', 'neutros'])
        for (final c in (palette[key] as List? ?? const [])) hexColor((c as Map)['hex'] as String),
    ].take(5).toList();
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.accent,
          backgroundColor: AppColors.surface,
          onRefresh: () async {
            ref.invalidate(insightsProvider);
            ref.invalidate(savedOutfitsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, Space.xxxl),
            children: [
              const Eyebrow('Para você'),
              const SizedBox(height: Space.xs),
              Semantics(header: true, child: Text('Descobrir', style: display(36))),
              const SizedBox(height: Space.lg),
              insights.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(insightsProvider)),
                data: (d) => _Cover(d: d),
              ),
              const SizedBox(height: Space.xxl),
              _Feature(
                title: 'Coloração',
                text: color == null
                    ? 'Descubra quais cores ficam bem perto do seu rosto. Opcional e preliminar.'
                    : 'Sua leitura: ${(color['result_label'] as String).replaceAll(' · ', ', ')}.',
                mark: _Swatches(swatches.isEmpty ? const [Couture.terracotta, Couture.green, Couture.bone, Couture.brass, Couture.obsidian] : swatches),
                onTap: () => context.push('/cores'),
              ),
              _Feature(
                title: 'Tamanhos',
                text: 'Qual tamanho pedir em cada marca, a partir das suas medidas e da tabela oficial.',
                mark: const _Ruler(),
                onTap: () => context.push('/tamanhos'),
              ),
              Container(height: 1, color: AppColors.line),
              insights.maybeWhen(data: (d) => _Columns(d: d), orElse: () => const SizedBox.shrink()),
              if (saved != null && saved.isNotEmpty) ...[
                const SizedBox(height: Space.xxl),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: 'Looks salvos', style: display(24, italic: true)),
                      TextSpan(text: '  ${saved.length}', style: ui(14, color: AppColors.inkMuted, tabular: true)),
                    ],
                  ),
                ),
                const SizedBox(height: Space.md),
                SizedBox(
                  height: 300,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: saved.length.clamp(0, 8),
                    separatorBuilder: (_, _) => const SizedBox(width: Space.md),
                    itemBuilder: (_, i) {
                      final o = saved[i];
                      return SizedBox(
                        width: 200,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CuttingTable(o, onPieceTap: (p) => context.push('/peca/${p.item.id}')),
                            const SizedBox(height: Space.sm),
                            if (o.occasionLabel != null) Text(o.occasionLabel!, style: display(15, italic: true, color: AppColors.accent)),
                            Text(
                              o.pieces.where((p) => p.role != 'bag').map((p) => p.item.name).join(' + '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: ui(13, weight: FontWeight.w600, color: AppColors.ink, height: 1.3),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The cover figure: how many looks the wardrobe already makes.
class _Cover extends StatelessWidget {
  const _Cover({required this.d});
  final Json d;
  @override
  Widget build(BuildContext context) {
    final total = d['total_items'] as int;
    final combos = d['approx_combinations'] as int? ?? 0;
    final big = combos > 999 ? '999' : '$combos';
    return Semantics(
      label: '${combos > 999 ? 'Mais de 999' : combos} combinações possíveis, aproximadamente, com as suas $total peças.',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(big, style: display(104, height: 0.85, highContrast: true, color: AppColors.inkStrong)),
          const SizedBox(width: Space.md),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '${combos > 999 ? 'ou mais ' : ''}combinações possíveis com as suas $total peças, aproximadamente.',
                style: ui(15, color: AppColors.ink, height: 1.4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A feature line: a small mark, a display title and one sentence.
class _Feature extends StatelessWidget {
  const _Feature({required this.title, required this.text, required this.mark, required this.onTap});
  final String title, text;
  final Widget mark;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$title. $text',
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: Space.lg),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: display(28)),
                  const SizedBox(height: Space.xs),
                  Text(text, style: ui(14.5, color: AppColors.inkMuted, height: 1.45)),
                ],
              ),
            ),
            const SizedBox(width: Space.lg),
            SizedBox(width: 72, height: 72, child: mark),
          ],
        ),
      ),
    ),
  );
}

/// Fabric swatches fanned out: the user's palette when there is one.
class _Swatches extends StatelessWidget {
  const _Swatches(this.colors);
  final List<Color> colors;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      for (var i = 0; i < colors.length; i++)
        Positioned(
          left: i * 10.0,
          top: 6 + (i.isEven ? 0 : 6),
          child: Transform.rotate(
            angle: (i - 2) * 0.08,
            child: Container(
              width: 30,
              height: 54,
              decoration: BoxDecoration(
                color: colors[i],
                border: Border.all(color: Couture.obsidian.withValues(alpha: 0.6), width: 0.5),
                boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 4, offset: Offset(1, 2))],
              ),
            ),
          ),
        ),
    ],
  );
}

/// A tailor's tape measure, drawn.
class _Ruler extends StatelessWidget {
  const _Ruler();
  @override
  Widget build(BuildContext context) => Transform.rotate(angle: -0.5, child: const CustomPaint(painter: _RulerPainter()));
}

class _RulerPainter extends CustomPainter {
  const _RulerPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(-6, size.height * 0.38, size.width + 12, size.height * 0.24);
    canvas.drawRect(r, Paint()..color = Couture.bone);
    final tick = Paint()
      ..color = Couture.obsidian
      ..strokeWidth = 1;
    for (var i = 0; i * 5.0 < r.width; i++) {
      final x = r.left + i * 5.0;
      canvas.drawLine(Offset(x, r.top), Offset(x, r.top + (i % 5 == 0 ? r.height * 0.55 : r.height * 0.28)), tick);
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) => false;
}

/// Short columns: pieces resting too long, and what would widen the wardrobe.
class _Columns extends StatelessWidget {
  const _Columns({required this.d});
  final Json d;
  @override
  Widget build(BuildContext context) {
    final gaps = List<Json>.from((d['gaps'] ?? []).map((e) => Map<String, dynamic>.from(e)));
    final under = List<Json>.from((d['underused'] ?? []).map((e) => Map<String, dynamic>.from(e)));
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: Space.xxl, bottom: Space.sm),
      child: Semantics(header: true, child: Text(text, style: display(24, italic: true, height: 1.2))),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (under.isNotEmpty) ...[
          heading('Paradas há mais de 60 dias'),
          for (final u in under.take(4))
            Semantics(
              button: true,
              child: InkWell(
                onTap: () => context.push('/peca/${u['id']}'),
                child: Container(
                  constraints: const BoxConstraints(minHeight: minTouch),
                  padding: const EdgeInsets.symmetric(vertical: Space.md),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(u['name'], style: ui(16, weight: FontWeight.w600, color: AppColors.ink)),
                      const SizedBox(height: 2),
                      Text(
                        u['wear_count'] == 0
                            ? 'Nunca registrada como usada.'
                            : 'Usada ${u['wear_count']} vezes, a última em ${_date(u['last_worn_at'])}.',
                        style: ui(13.5, color: AppColors.inkMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
        if (gaps.isNotEmpty) ...[
          heading('O que ampliaria suas combinações'),
          for (final g in gaps)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(g['title'], style: ui(16, weight: FontWeight.w600, color: AppColors.ink)),
                  const SizedBox(height: 2),
                  Text(g['why'], style: ui(14, color: AppColors.inkMuted, height: 1.45)),
                ],
              ),
            ),
          Text(d['note'] ?? '', style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    );
  }
}

String _date(String? iso) => iso == null ? 'data desconhecida' : DateFormat("d 'de' MMMM", 'pt_BR').format(DateTime.parse(iso));
