import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_stylist/core/models.dart';
import 'package:personal_stylist/core/providers.dart';
import 'package:personal_stylist/design/components/basics.dart';
import 'package:personal_stylist/design/components/outfit_card.dart';
import 'package:personal_stylist/design/theme.dart';

Json _item(String id, String name, String category, {List<String> hex = const ['#F3EAD7']}) => {
      'id': id,
      'name': name,
      'category': category,
      'dominant_colors': ['off_white'],
      'color_hex': hex,
      'formality': 2,
      'warmth': 2,
      'is_favorite': false,
      'archived': false,
      'laundry_status': 'clean',
      'wear_count': 0,
      'style_tags': <String>[],
      'season_tags': <String>[],
      'images': {'thumb_url': null, 'image_url': null},
    };

Json _outfit({Json? ai}) => {
      'id': 'o1',
      'title': 'Look',
      'occasion': 'casual',
      'occasion_label': 'Dia a dia',
      'status': 'suggested',
      'score': 0.8,
      'signals': {},
      'explanation': {
        'source': 'regras',
        'por_que_funciona': ['Neutros combinam entre si.'],
        'condicoes': ['Sem dados de clima: este look não foi ajustado à temperatura.'],
        'trocas': [],
        'faltando': [],
        'ajustado_ao_clima': false,
        'ai': ?ai,
      },
      'items': [
        {'role': 'top', 'role_label': 'Parte de cima', 'item': _item('i1', 'Tricô off-white', 'top')},
        {'role': 'bottom', 'role_label': 'Parte de baixo', 'item': _item('i2', 'Calça preta', 'bottom', hex: ['#111111'])},
        {'role': 'shoes', 'role_label': 'Calçado', 'item': _item('i3', 'Mocassim caramelo', 'shoes')},
      ],
    };

Widget _wrap(Widget child) => MaterialApp(theme: buildTheme(), home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  group('models', () {
    test('Outfit parses pieces and explanation', () {
      final o = Outfit(_outfit());
      expect(o.pieces.map((p) => p.item.name), ['Tricô off-white', 'Calça preta', 'Mocassim caramelo']);
      expect(o.why, ['Neutros combinam entre si.']);
      expect(o.weatherAdjusted, isFalse);
      expect(o.ai, isNull);
    });

    test('consentGranted reads the purposes list', () {
      final c = {
        'version': '2026-12-20',
        'purposes': [
          {'purpose': 'color_analysis', 'label': 'x', 'granted': true},
          {'purpose': 'ai_text_processing', 'label': 'y', 'granted': false},
        ],
      };
      expect(consentGranted(c, 'color_analysis'), isTrue);
      expect(consentGranted(c, 'ai_text_processing'), isFalse);
      expect(consentGranted(c, 'garment_image_processing'), isFalse);
      expect(consentGranted({}, 'color_analysis'), isFalse);
    });

    test('WardrobeQuery maps filters to API params', () {
      const q = WardrobeQuery(q: 'linho', category: 'top', sort: 'name', filter: 'lavar');
      expect(q.toQuery(0), {'q': 'linho', 'category': 'top', 'sort': 'name', 'limit': 40, 'offset': 0, 'laundry': 'dirty'});
      expect(q.copy(clearFilter: true).toQuery(0).containsKey('laundry'), isFalse);
      expect(const WardrobeQuery(filter: 'parados').toQuery(0)['not_worn_days'], 60);
    });
  });

  group('widgets', () {
    testWidgets('OutfitCard shows pieces, reasons and the honest weather note', (t) async {
      await t.pumpWidget(_wrap(OutfitCard(Outfit(_outfit()), actions: OutfitActions(onSave: () {}, onExplainAI: () {}))));
      expect(find.text('Tricô off-white + Calça preta + Mocassim caramelo'), findsOneWidget);
      expect(find.text('Neutros combinam entre si.'), findsOneWidget);
      expect(find.textContaining('não foi ajustado à temperatura'), findsOneWidget);
      expect(find.text('Todas as peças são do seu guarda-roupa.'), findsOneWidget);
      expect(find.text('Salvar look'), findsOneWidget);
      expect(find.text('Explicação da IA'), findsOneWidget);
    });

    testWidgets('OutfitCard hides the AI button once an AI explanation exists', (t) async {
      final ai = {'resumo': 'Um look neutro e confortável.', 'model': 'local'};
      await t.pumpWidget(_wrap(OutfitCard(Outfit(_outfit(ai: ai)), actions: OutfitActions(onExplainAI: () {}))));
      expect(find.text('Explicação da IA'), findsNothing);
    });

    testWidgets('ChoiceWrap single mode keeps one selection', (t) async {
      var selected = <String>{'a'};
      await t.pumpWidget(_wrap(StatefulBuilder(
        builder: (c, set) => ChoiceWrap(
          single: true,
          options: const [('a', 'Alfa'), ('b', 'Beta')],
          selected: selected,
          onChanged: (v) => set(() => selected = v),
        ),
      )));
      await t.tap(find.text('Beta'));
      await t.pump();
      expect(selected, {'b'});
    });

    testWidgets('ConfidenceBadge never claims more than it is given', (t) async {
      await t.pumpWidget(_wrap(const ConfidenceBadge('media')));
      expect(find.textContaining('média'), findsOneWidget);
      await t.pumpWidget(_wrap(const ConfidenceBadge(null)));
      expect(find.textContaining('baixa'), findsOneWidget);
    });

    testWidgets('interactive elements meet the 48dp touch target guideline', (t) async {
      final handle = t.ensureSemantics();
      await t.pumpWidget(_wrap(OutfitCard(Outfit(_outfit()), actions: OutfitActions(onSave: () {}, onWear: () {}, onSwap: () {}))));
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  });
}
