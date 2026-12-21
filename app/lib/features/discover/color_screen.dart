import 'dart:typed_data';
import 'dart:ui' as dui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/tokens.dart';

/// Color analysis. Privacy by design: the photo is decoded in memory on the
/// device; only the colors the person taps (hex values) go to the server.
class ColorAnalysisScreen extends ConsumerStatefulWidget {
  const ColorAnalysisScreen({super.key});
  @override
  ConsumerState<ColorAnalysisScreen> createState() => _ColorState();
}

enum _Target { skin, hair, eyes, white }

const _targetLabels = {
  _Target.skin: 'Pele (toque em 2 ou 3 pontos: testa, bochecha, queixo)',
  _Target.hair: 'Cabelo (raiz, se tiver tintura)',
  _Target.eyes: 'Olhos (íris)',
  _Target.white: 'Papel branco perto do rosto (melhora a precisão)',
};

class _ColorState extends ConsumerState<ColorAnalysisScreen> {
  bool _analyzing = false, _starting = false;
  Uint8List? _rgba;
  int _w = 0, _h = 0;
  Uint8List? _preview;
  _Target _target = _Target.skin;
  final List<String> _skin = [];
  String? _hair, _eyes, _white;
  bool _light = false, _noMakeup = false, _noFilter = false;

  Future<void> _start() async {
    final consents = await ref.read(consentsProvider.future);
    if (!mounted) return;
    if (!consentGranted(consents, 'color_analysis')) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Análise de coloração'),
          content: const SingleChildScrollView(
            child: Text(
              'Como funciona: você escolhe uma selfie, que fica só no seu aparelho. Você toca na pele, no cabelo e nos olhos, '
              'e o app envia apenas esses códigos de cor (ex.: #C68E6A) para o servidor calcular uma paleta.\n\n'
              'A foto não é enviada nem guardada. O resultado é uma estimativa preliminar, sem relação com saúde ou etnia, '
              'e você pode corrigir ou apagar quando quiser.',
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Agora não')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Concordo')),
          ],
        ),
      );
      if (ok != true) return;
      try {
        await ref.read(apiProvider).put('/me/consents', {'purpose': 'color_analysis', 'granted': true});
        ref.invalidate(consentsProvider);
      } catch (e) {
        if (mounted) showMessage(context, ApiClient.toApiException(e).message);
        return;
      }
    }
    setState(() => _starting = true);
  }

  Future<void> _pick(ImageSource src) async {
    try {
      final f = await ImagePicker().pickImage(source: src, maxWidth: 1200, maxHeight: 1200, preferredCameraDevice: CameraDevice.front);
      if (f == null) return;
      final bytes = await f.readAsBytes();
      final codec = await dui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(format: dui.ImageByteFormat.rawRgba);
      setState(() {
        _preview = bytes;
        _w = frame.image.width;
        _h = frame.image.height;
        _rgba = data!.buffer.asUint8List();
        _skin.clear();
        _hair = _eyes = _white = null;
        _target = _Target.skin;
      });
      frame.image.dispose();
    } catch (_) {
      if (mounted) showMessage(context, 'Não consegui abrir essa imagem. Tente outra foto.');
    }
  }

  /// Average a 7×7 patch around the tapped pixel to reduce noise.
  String _sample(Offset local, Size box) {
    final cx = (local.dx / box.width * _w).clamp(0, _w - 1).toInt();
    final cy = (local.dy / box.height * _h).clamp(0, _h - 1).toInt();
    var r = 0, g = 0, b = 0, n = 0;
    for (var y = cy - 3; y <= cy + 3; y++) {
      for (var x = cx - 3; x <= cx + 3; x++) {
        if (x < 0 || y < 0 || x >= _w || y >= _h) continue;
        final i = (y * _w + x) * 4;
        r += _rgba![i];
        g += _rgba![i + 1];
        b += _rgba![i + 2];
        n++;
      }
    }
    String h(int v) => (v ~/ n).toRadixString(16).padLeft(2, '0');
    return '#${h(r)}${h(g)}${h(b)}'.toUpperCase();
  }

  void _onTap(Offset local, Size box) {
    final hex = _sample(local, box);
    setState(() {
      switch (_target) {
        case _Target.skin:
          if (_skin.length >= 4) _skin.removeAt(0);
          _skin.add(hex);
          if (_skin.length >= 3) _target = _Target.hair;
        case _Target.hair:
          _hair = hex;
          _target = _Target.eyes;
        case _Target.eyes:
          _eyes = hex;
          _target = _Target.white;
        case _Target.white:
          _white = hex;
      }
    });
  }

  Future<void> _analyze() async {
    setState(() => _analyzing = true);
    try {
      await ref.read(apiProvider).post('/color-analysis', {
        'skin': _skin,
        'hair': ?_hair,
        'eyes': ?_eyes,
        'white_reference': ?_white,
        'checklist': {'natural_indirect_light': _light, 'no_makeup_on_samples': _noMakeup, 'no_filter': _noFilter},
      });
      ref.invalidate(latestColorProvider);
      setState(() {
        // Drop the photo from memory as soon as the samples are sent.
        _rgba = null;
        _preview = null;
        _starting = false;
      });
    } catch (e) {
      if (mounted) showMessage(context, ApiClient.toApiException(e).message);
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final latest = ref.watch(latestColorProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Coloração pessoal')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: _starting
              ? _capture(context)
              : AsyncView<Json?>(
                  value: latest,
                  onRetry: () => ref.invalidate(latestColorProvider),
                  data: (r) => r == null ? _intro(context) : _Result(r: r, onRedo: _start),
                ),
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, Space.md, 20, Space.xxxl),
      children: [
        const Eyebrow('Opcional e preliminar'),
        const SizedBox(height: Space.sm),
        Text('Descubra cores que favorecem você.', style: display(34)),
        const SizedBox(height: Space.md),
        Text(
          'Uma estimativa de subtom (quente, frio ou neutro) e contraste a partir de amostras de cor — com o nível de confiança '
          'e as limitações sempre visíveis. Serve como ponto de partida, não como regra.',
          style: t.bodyLarge?.copyWith(color: AppColors.inkMuted),
        ),
        const SizedBox(height: Space.xl),
        for (final (i, s) in const [
          (LucideIcons.sun, 'Luz natural indireta, perto de uma janela, sem sol direto.'),
          (LucideIcons.scanFace, 'Rosto sem maquiagem nas áreas de amostra e sem filtro.'),
          (LucideIcons.fileText, 'Segure uma folha branca perto do rosto para calibrar a cor.'),
          (LucideIcons.smartphone, 'A foto fica só no aparelho. Enviamos apenas os códigos das cores.'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: Space.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(i, color: AppColors.accent, size: 20),
                const SizedBox(width: Space.md),
                Expanded(child: Text(s, style: t.bodyMedium)),
              ],
            ),
          ),
        const SizedBox(height: Space.lg),
        FilledButton(onPressed: _start, child: const Text('Começar')),
      ],
    );
  }

  Widget _capture(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (_preview == null) {
      return ListView(
        padding: Space.screen,
        children: [
          const SizedBox(height: Space.lg),
          Text('Escolha uma selfie', style: display(30)),
          const SizedBox(height: Space.md),
          Text('Ela não sai do seu aparelho.', style: t.bodyMedium?.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: Space.xl),
          FilledButton.icon(
            onPressed: () => _pick(ImageSource.camera),
            icon: const Icon(LucideIcons.camera),
            label: const Text('Tirar selfie'),
          ),
          const SizedBox(height: Space.sm),
          OutlinedButton.icon(
            onPressed: () => _pick(ImageSource.gallery),
            icon: const Icon(LucideIcons.image),
            label: const Text('Escolher da galeria'),
          ),
          const SizedBox(height: Space.md),
          TextButton(onPressed: () => setState(() => _starting = false), child: const Text('Cancelar')),
        ],
      );
    }
    final ready = _skin.isNotEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, Space.xxxl),
      children: [
        Text('Toque na foto', style: t.titleMedium),
        const SizedBox(height: 4),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            for (final tg in _Target.values)
              ChoiceChip(
                label: Text(switch (tg) {
                  _Target.skin => 'Pele',
                  _Target.hair => 'Cabelo',
                  _Target.eyes => 'Olhos',
                  _Target.white => 'Papel branco',
                }),
                selected: _target == tg,
                onSelected: (_) => setState(() => _target = tg),
              ),
          ],
        ),
        const SizedBox(height: Space.sm),
        Text(_targetLabels[_target]!, style: t.bodySmall),
        const SizedBox(height: Space.md),
        ClipRRect(
          borderRadius: const BorderRadius.all(Radii.md),
          child: AspectRatio(
            aspectRatio: _w / _h,
            child: LayoutBuilder(
              builder: (_, c) => GestureDetector(
                onTapUp: (d) => _onTap(d.localPosition, c.biggest),
                child: Image.memory(_preview!, fit: BoxFit.fill, gaplessPlayback: true, semanticLabel: 'Sua selfie (não é enviada)'),
              ),
            ),
          ),
        ),
        const SizedBox(height: Space.lg),
        _SampleRow('Pele', _skin, onClear: () => setState(_skin.clear)),
        _SampleRow('Cabelo', [?_hair], onClear: () => setState(() => _hair = null)),
        _SampleRow('Olhos', [?_eyes], onClear: () => setState(() => _eyes = null)),
        _SampleRow('Papel branco', [?_white], onClear: () => setState(() => _white = null)),
        const SizedBox(height: Space.md),
        Text('Confirme as condições da foto', style: t.titleSmall),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _light,
          onChanged: (v) => setState(() => _light = v!),
          title: const Text('Luz natural indireta'),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _noMakeup,
          onChanged: (v) => setState(() => _noMakeup = v!),
          title: const Text('Sem maquiagem nos pontos tocados'),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _noFilter,
          onChanged: (v) => setState(() => _noFilter = v!),
          title: const Text('Sem filtro'),
        ),
        const SizedBox(height: Space.md),
        FilledButton(
          onPressed: ready && !_analyzing ? _analyze : null,
          child: Text(_analyzing ? 'Calculando…' : (ready ? 'Ver minha paleta' : 'Toque na pele para continuar')),
        ),
        TextButton(onPressed: () => setState(() => (_preview = null, _rgba = null)), child: const Text('Trocar foto')),
      ],
    );
  }
}

class _SampleRow extends StatelessWidget {
  const _SampleRow(this.label, this.hexes, {required this.onClear});
  final String label;
  final List<String> hexes;
  final VoidCallback onClear;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Row(
      children: [
        SizedBox(width: 110, child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
        if (hexes.isEmpty) Text('—', style: Theme.of(context).textTheme.bodySmall),
        for (final h in hexes)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ColorDot(h, size: 24, label: '$label $h'),
          ),
        const Spacer(),
        if (hexes.isNotEmpty) IconButton(tooltip: 'Limpar $label', icon: const Icon(LucideIcons.x, size: 18), onPressed: onClear),
      ],
    ),
  );
}

class _Result extends ConsumerWidget {
  const _Result({required this.r, required this.onRedo});
  final Json r;
  final VoidCallback onRedo;

  static const _directions = {
    'quente_claro': 'Quente e claro',
    'quente_profundo': 'Quente e profundo',
    'frio_claro': 'Frio e claro',
    'frio_profundo': 'Frio e profundo',
    'neutro_claro': 'Neutro e claro',
    'neutro_profundo': 'Neutro e profundo',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final palette = Map<String, dynamic>.from(r['palette'] ?? {});
    final m = Map<String, dynamic>.from(r['measurements'] ?? {});
    final warnings = List<String>.from(m['warnings'] ?? []);
    final limitations = List<String>.from(r['limitations'] ?? []);
    Widget group(String key, String title) {
      final list = List<Json>.from((palette[key] ?? []).map((e) => Map<String, dynamic>.from(e)));
      if (list.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: Space.xl),
          Text(title, style: t.titleSmall),
          const SizedBox(height: Space.md),
          Wrap(
            spacing: Space.md,
            runSpacing: Space.md,
            children: [
              for (final c in list)
                SizedBox(
                  width: 88,
                  child: Column(
                    children: [
                      Container(
                        height: 64,
                        decoration: BoxDecoration(
                          color: hexColor(c['hex']),
                          borderRadius: const BorderRadius.all(Radii.sm),
                          border: Border.all(color: AppColors.line),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(c['name'], style: t.bodySmall, textAlign: TextAlign.center),
                    ],
                  ),
                ),
            ],
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, Space.md, 20, Space.xxxl),
      children: [
        Row(children: [const Eyebrow('Sua paleta'), const Spacer(), ConfidenceBadge(r['confidence'])]),
        const SizedBox(height: Space.sm),
        Text((r['result_label'] as String? ?? '').replaceAll(' · ', ', '), style: display(30)),
        if (palette['season_approx'] != null) ...[
          const SizedBox(height: Space.sm),
          Text('Aproximação no sistema de estações: ${palette['season_approx']}', style: t.bodyMedium?.copyWith(color: AppColors.inkMuted)),
        ],
        for (final w in warnings) ...[const SizedBox(height: Space.sm), Notice(w, kind: NoticeKind.warning)],
        group('neutros', 'Neutros para a base'),
        group('destaques', 'Cores de destaque'),
        group('evitar_perto_do_rosto', 'Talvez evitar perto do rosto'),
        const SizedBox(height: Space.xl),
        Notice(limitations.join('\n'), title: 'Limitações'),
        const SizedBox(height: Space.xl),
        Text('Não parece com você?', style: t.titleSmall),
        const SizedBox(height: Space.sm),
        Text('Você conhece sua pele melhor do que qualquer cálculo. Ajuste a direção:', style: t.bodySmall),
        const SizedBox(height: Space.sm),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            for (final e in _directions.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: palette['direction'] == e.key,
                onSelected: (_) => runAction(context, () async {
                  await ref.read(apiProvider).post('/color-analysis/${r['id']}/correct', {'direction': e.key});
                  ref.invalidate(latestColorProvider);
                }, success: 'Paleta ajustada.'),
              ),
          ],
        ),
        const SizedBox(height: Space.xl),
        OutlinedButton.icon(
          onPressed: onRedo,
          icon: const Icon(LucideIcons.refreshCw, size: 18),
          label: const Text('Refazer com outra foto'),
        ),
        TextButton.icon(
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Apagar análise de cor?'),
                content: const Text('Todas as suas análises de coloração serão apagadas.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Apagar')),
                ],
              ),
            );
            if (ok == true && context.mounted) {
              await runAction(context, () async {
                await ref.read(apiProvider).delete('/color-analysis');
                ref.invalidate(latestColorProvider);
              }, success: 'Análise apagada.');
            }
          },
          icon: const Icon(LucideIcons.trash2, size: 18),
          label: const Text('Apagar análise'),
        ),
      ],
    );
  }
}
