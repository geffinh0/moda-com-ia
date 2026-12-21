import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/components/garment.dart';
import '../../design/tokens.dart';

/// Create (manual or from photo) or edit a garment. AI suggestions are only
/// pre-filled values, visibly marked, that the user confirms by saving.
class ItemFormScreen extends ConsumerStatefulWidget {
  const ItemFormScreen({super.key, this.useCamera = false, this.editId});
  final bool useCamera;
  final String? editId;
  @override
  ConsumerState<ItemFormScreen> createState() => _ItemFormState();
}

class _ItemFormState extends ConsumerState<ItemFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _brand = TextEditingController();
  final _size = TextEditingController();
  final _notes = TextEditingController();
  String? category, subcategory, pattern, fit;
  Set<String> colors = {}, styleTags = {}, seasons = {};
  List<String> colorHex = [];
  int formality = 2, warmth = 2;
  bool favorite = false;

  // photo flow
  String? uploadId, thumbUrl, retention;
  bool analyzing = false, saving = false, loadedEdit = false;
  Json? analysis;
  final Set<String> aiFilled = {};
  WardrobeItem? editing;

  bool get isEdit => widget.editId != null;

  @override
  void initState() {
    super.initState();
    if (widget.useCamera) WidgetsBinding.instance.addPostFrameCallback((_) => _pickPhoto());
  }

  @override
  void dispose() {
    for (final c in [_name, _brand, _size, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _loadEdit(WardrobeItem it) {
    if (loadedEdit) return;
    loadedEdit = true;
    editing = it;
    _name.text = it.name;
    _brand.text = it.brand ?? '';
    _size.text = it.sizeLabel ?? '';
    _notes.text = it.notes ?? '';
    category = it.category;
    subcategory = it.subcategory;
    pattern = it.pattern;
    fit = it.fit;
    colors = it.colors.toSet();
    colorHex = it.colorHex;
    styleTags = it.styleTags.toSet();
    seasons = it.seasonTags.toSet();
    formality = it.formality;
    warmth = it.warmth;
    favorite = it.favorite;
  }

  Future<bool> _ensurePhotoConsent() async {
    final consents = await ref.read(consentsProvider.future);
    if (consentGranted(consents, 'garment_image_processing')) return true;
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Processar fotos de roupas'),
        content: const SingleChildScrollView(
          child: Text(
            'Para sugerir cores e estampa, a foto da peça é enviada ao nosso servidor, onde removemos os metadados (como localização) '
            'e analisamos só as cores dos pixels. Não identificamos pessoas nem usamos suas fotos para treinar modelos.\n\n'
            'Se você não salvar a peça, a foto é apagada automaticamente. Você pode revogar essa permissão em Privacidade. '
            'Dica: fotografe a peça sozinha, sem rosto ou corpo.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cadastrar sem foto')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Permitir')),
        ],
      ),
    );
    if (ok != true) return false;
    await ref.read(apiProvider).put('/me/consents', {'purpose': 'garment_image_processing', 'granted': true});
    ref.invalidate(consentsProvider);
    return true;
  }

  Future<void> _pickPhoto([ImageSource? source]) async {
    try {
      if (!await _ensurePhotoConsent()) return;
    } catch (e) {
      if (mounted) showMessage(context, ApiClient.toApiException(e).message);
      return;
    }
    if (!mounted) return;
    source ??= await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              minTileHeight: 56,
              leading: const Icon(LucideIcons.camera),
              title: const Text('Tirar foto'),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
            ListTile(
              minTileHeight: 56,
              leading: const Icon(LucideIcons.image),
              title: const Text('Escolher da galeria'),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
            const SizedBox(height: Space.md),
          ],
        ),
      ),
    );
    if (source == null) return;
    final XFile? file;
    try {
      file = await ImagePicker().pickImage(source: source, maxWidth: 2048, maxHeight: 2048, imageQuality: 90);
    } catch (_) {
      if (mounted) showMessage(context, 'Não consegui abrir a câmera/galeria. Verifique as permissões do aparelho.');
      return;
    }
    if (file == null) return;
    setState(() => analyzing = true);
    try {
      final bytes = await file.readAsBytes();
      final r = await ref.read(apiProvider).uploadImage('/wardrobe/analyze-image', bytes, file.name);
      final a = Map<String, dynamic>.from(r['analysis'] ?? {});
      final attrs = Map<String, dynamic>.from(a['attributes'] ?? {});
      setState(() {
        uploadId = r['upload_id'];
        thumbUrl = r['thumb_url'];
        retention = r['retention'];
        analysis = a;
        aiFilled.clear();
        final dc = attrs['dominant_colors']?['value'];
        if (dc is List && dc.isNotEmpty && colors.isEmpty) {
          colors = Set<String>.from(dc.take(2));
          colorHex = List<String>.from(attrs['color_hex']?['value'] ?? []).take(colors.length).toList();
          aiFilled.add('colors');
        }
        final p = attrs['pattern']?['value'];
        if (p is String && pattern == null) {
          pattern = p;
          aiFilled.add('pattern');
        }
      });
    } catch (e) {
      if (mounted) showMessage(context, ApiClient.toApiException(e).message);
    } finally {
      if (mounted) setState(() => analyzing = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (category == null) {
      showMessage(context, 'Escolha o tipo de peça.');
      return;
    }
    setState(() => saving = true);
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'category': category,
      'subcategory': subcategory,
      'dominant_colors': colors.toList(),
      'color_hex': colorHex.length == colors.length ? colorHex : <String>[],
      'pattern': pattern,
      'fit': fit,
      'formality': formality,
      'warmth': warmth,
      'style_tags': styleTags.toList(),
      'season_tags': seasons.toList(),
      'brand': _brand.text.trim().isEmpty ? null : _brand.text.trim(),
      'size_label': _size.text.trim().isEmpty ? null : _size.text.trim(),
      'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      'is_favorite': favorite,
    };
    final api = ref.read(apiProvider);
    try {
      if (isEdit) {
        await api.patch('/wardrobe/${widget.editId}', body);
        ref.invalidate(itemProvider(widget.editId!));
      } else {
        await api.post('/wardrobe', {
          ...body,
          'upload_id': ?uploadId,
          'ai_suggestions_accepted': [if (aiFilled.contains('colors')) 'dominant_colors', if (aiFilled.contains('pattern')) 'pattern'],
        });
      }
      invalidateWardrobe(ref);
      if (!mounted) return;
      showMessage(context, isEdit ? 'Peça atualizada.' : 'Peça adicionada ao guarda-roupa.');
      context.pop();
    } catch (e) {
      if (mounted) showMessage(context, ApiClient.toApiException(e).message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cat = ref.watch(catalogProvider);
    if (isEdit) {
      final it = ref.watch(itemProvider(widget.editId!));
      if (it.value != null) _loadEdit(it.value!);
      if (!loadedEdit) {
        return Scaffold(
          appBar: AppBar(),
          body: AsyncView(value: it, data: (_) => const SizedBox(), onRetry: () => ref.invalidate(itemProvider(widget.editId!))),
        );
      }
    }
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Editar peça' : 'Nova peça')),
      body: AsyncView<Catalog>(
        value: cat,
        onRetry: () => ref.invalidate(catalogProvider),
        data: (c) => Form(
          key: _form,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(padding: const EdgeInsets.fromLTRB(20, Space.md, 20, 120), children: _fields(c)),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: saving || analyzing ? null : _save,
            child: Text(saving ? 'Salvando…' : (isEdit ? 'Salvar alterações' : 'Salvar peça')),
          ),
        ),
      ),
    );
  }

  Widget _aiMark(String key) => aiFilled.contains(key)
      ? Padding(
          padding: const EdgeInsets.only(left: Space.sm),
          child: Tooltip(
            message: 'Sugerido pela análise da foto. Confira e ajuste.',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: const BoxDecoration(color: AppColors.clayTint, borderRadius: BorderRadius.all(Radii.pill)),
              child: Text(
                'sugestão',
                style: ui(12, weight: FontWeight.w600, color: AppColors.clayDeep),
              ),
            ),
          ),
        )
      : const SizedBox.shrink();

  Widget _label(String s, [String? aiKey]) => Padding(
    padding: const EdgeInsets.only(top: Space.xl, bottom: Space.sm),
    child: Row(
      children: [
        Text(s, style: Theme.of(context).textTheme.titleSmall),
        if (aiKey != null) _aiMark(aiKey),
      ],
    ),
  );

  List<Widget> _fields(Catalog c) {
    final t = Theme.of(context).textTheme;
    final warnings = List<String>.from(analysis?['warnings'] ?? []);
    return [
      if (!isEdit) ...[
        Surface(
          padding: const EdgeInsets.all(Space.md),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.all(Radii.sm),
                child: SizedBox(
                  width: 88,
                  height: 110,
                  child: analyzing
                      ? const ColoredBox(
                          color: AppColors.sageTint,
                          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : thumbUrl != null
                      ? Image.network(thumbUrl!, fit: BoxFit.cover, semanticLabel: 'Foto da peça')
                      : ColoredBox(
                          color: AppColors.sageTint,
                          child: Icon(category == null ? LucideIcons.shirt : categoryIcon(category!), color: AppColors.forest),
                        ),
                ),
              ),
              const SizedBox(width: Space.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(analyzing ? 'Analisando cores…' : (thumbUrl == null ? 'Foto (opcional)' : 'Foto adicionada'), style: t.titleSmall),
                    const SizedBox(height: 4),
                    Text(thumbUrl == null ? 'Peça sozinha, em superfície lisa e com boa luz.' : (retention ?? ''), style: t.bodySmall),
                    const SizedBox(height: Space.sm),
                    OutlinedButton.icon(
                      onPressed: analyzing ? null : () => _pickPhoto(),
                      icon: const Icon(LucideIcons.camera, size: 18),
                      label: Text(thumbUrl == null ? 'Adicionar foto' : 'Trocar foto'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        for (final w in warnings) ...[const SizedBox(height: Space.sm), Notice(w, kind: NoticeKind.warning)],
        if (aiFilled.isNotEmpty) ...[
          const SizedBox(height: Space.sm),
          const Notice(
            'Preenchi as cores e a estampa a partir da foto. É só uma estimativa — confira antes de salvar. '
            'Tipo, nome e caimento ficam por sua conta.',
          ),
        ],
      ],
      _label('Tipo de peça *'),
      ChoiceWrap(
        single: true,
        options: [for (final o in c.categories) (o.key, o.label)],
        selected: {?category},
        onChanged: (v) => setState(() => (category = v.firstOrNull, subcategory = null)),
      ),
      if (category != null && c.subcategories(category!).isNotEmpty) ...[
        _label('Qual?'),
        ChoiceWrap(
          single: true,
          options: [for (final s in c.subcategories(category!)) (s, s[0].toUpperCase() + s.substring(1).replaceAll('_', ' '))],
          selected: {?subcategory},
          onChanged: (v) => setState(() => subcategory = v.firstOrNull),
        ),
      ],
      _label('Nome *'),
      TextFormField(
        controller: _name,
        maxLength: 120,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Ex.: Camisa de linho branca'),
        validator: (v) => (v == null || v.trim().isEmpty) ? 'Dê um nome para reconhecer a peça.' : null,
      ),
      _label('Cores (até 4)', 'colors'),
      Wrap(
        spacing: Space.sm,
        runSpacing: Space.sm,
        children: [
          for (final o in c.colors)
            FilterChip(
              avatar: ColorDot(o.hex!, size: 16),
              label: Text(o.label),
              selected: colors.contains(o.key),
              onSelected: (v) => setState(() {
                if (v && colors.length >= 4) return;
                colors = v ? {...colors, o.key} : ({...colors}..remove(o.key));
                colorHex = []; // user changed: drop photo-measured hex
                aiFilled.remove('colors');
              }),
            ),
        ],
      ),
      _label('Estampa', 'pattern'),
      ChoiceWrap(
        single: true,
        options: [for (final o in c.patterns) (o.key, o.label)],
        selected: {?pattern},
        onChanged: (v) => setState(() => (pattern = v.firstOrNull, aiFilled.remove('pattern'))),
      ),
      _label('Caimento'),
      ChoiceWrap(
        single: true,
        options: [for (final o in c.fits) (o.key, o.label)],
        selected: {?fit},
        onChanged: (v) => setState(() => fit = v.firstOrNull),
      ),
      _label('Formalidade'),
      _Scale(
        value: formality,
        labels: const ['Bem casual', 'Casual', 'Arrumado', 'Social', 'Gala'],
        onChanged: (v) => setState(() => formality = v),
      ),
      _label('Quanto aquece'),
      _Scale(
        value: warmth,
        labels: const ['Bem leve', 'Leve', 'Médio', 'Quente', 'Muito quente'],
        onChanged: (v) => setState(() => warmth = v),
      ),
      _label('Estações'),
      ChoiceWrap(options: [for (final o in c.seasons) (o.key, o.label)], selected: seasons, onChanged: (v) => setState(() => seasons = v)),
      _label('Estilo'),
      ChoiceWrap(
        options: [for (final s in c.styleTags) (s, s[0].toUpperCase() + s.substring(1))],
        selected: styleTags,
        onChanged: (v) => setState(() => styleTags = v.length > 10 ? styleTags : v),
      ),
      _label('Detalhes (opcional)'),
      Row(
        children: [
          Expanded(
            child: TextFormField(
              controller: _brand,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Marca'),
            ),
          ),
          const SizedBox(width: Space.md),
          SizedBox(
            width: 120,
            child: TextFormField(
              controller: _size,
              maxLength: 20,
              decoration: const InputDecoration(labelText: 'Tamanho'),
            ),
          ),
        ],
      ),
      TextFormField(
        controller: _notes,
        maxLength: 500,
        maxLines: 2,
        decoration: const InputDecoration(labelText: 'Observações'),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: favorite,
        onChanged: (v) => setState(() => favorite = v),
        title: const Text('Favorita'),
      ),
    ];
  }
}

class _Scale extends StatelessWidget {
  const _Scale({required this.value, required this.labels, required this.onChanged});
  final int value;
  final List<String> labels;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Slider(
        value: value.toDouble(),
        min: 1,
        max: 5,
        divisions: 4,
        label: labels[value - 1],
        semanticFormatterCallback: (v) => labels[v.round() - 1],
        onChanged: (v) => onChanged(v.round()),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.lg),
        child: Text(labels[value - 1], style: Theme.of(context).textTheme.bodySmall),
      ),
    ],
  );
}
