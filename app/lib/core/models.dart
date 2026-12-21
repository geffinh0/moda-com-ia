// Typed views over the API JSON (contract in docs/API.md).

typedef Json = Map<String, dynamic>;

class Option {
  const Option(this.key, this.label, {this.hex, this.extra = const {}});
  final String key;
  final String label;
  final String? hex;
  final Json extra;
}

class Catalog {
  Catalog(this.raw)
    : categories = _opts(raw['categories']),
      occasions = _opts(raw['occasions']),
      colors = (raw['colors'] as List)
          .map((c) => Option(c['key'], c['label'], hex: c['hex'], extra: Map<String, dynamic>.from(c)))
          .toList(),
      fits = _opts(raw['fits']),
      patterns = _opts(raw['patterns']),
      seasons = _opts(raw['seasons']),
      measurements = (raw['measurements'] as List).map((m) => Option(m['key'], m['label'], extra: Map<String, dynamic>.from(m))).toList(),
      feedbackTypes = _opts(raw['feedback_types']),
      laundry = _opts(raw['laundry_statuses']),
      styleTags = List<String>.from(raw['style_tags']),
      styleGoals = List<String>.from(raw['style_goals']),
      comfort = List<String>.from(raw['comfort_requirements']),
      cities = (raw['cities'] as List).map((c) => Option(c['code'], '${c['name']} - ${c['uf']}')).toList();

  final Json raw;
  final List<Option> categories, occasions, colors, fits, patterns, seasons, measurements, feedbackTypes, laundry, cities;
  final List<String> styleTags, styleGoals, comfort;

  static List<Option> _opts(dynamic list) =>
      (list as List).map((o) => Option(o['key'], o['label'], extra: Map<String, dynamic>.from(o))).toList();

  List<String> subcategories(String category) => List<String>.from(
    (raw['categories'] as List).firstWhere((c) => c['key'] == category, orElse: () => {'subcategories': []})['subcategories'],
  );

  String label(List<Option> list, String? key) => list.firstWhere((o) => o.key == key, orElse: () => Option(key ?? '', key ?? '—')).label;
  Option? color(String key) => colors.where((c) => c.key == key).firstOrNull;
}

class WardrobeItem {
  WardrobeItem(this.raw);
  final Json raw;
  String get id => raw['id'];
  String get name => raw['name'];
  String get category => raw['category'];
  String? get subcategory => raw['subcategory'];
  List<String> get colors => List<String>.from(raw['dominant_colors'] ?? []);
  List<String> get colorHex => List<String>.from(raw['color_hex'] ?? []);
  String? get pattern => raw['pattern'];
  String? get fit => raw['fit'];
  int get formality => raw['formality'];
  int get warmth => raw['warmth'];
  bool get favorite => raw['is_favorite'] == true;
  bool get archived => raw['archived'] == true;
  String get laundry => raw['laundry_status'];
  int get wearCount => raw['wear_count'];
  String? get lastWorn => raw['last_worn_at'];
  String? get thumbUrl => raw['images']?['thumb_url'];
  String? get imageUrl => raw['images']?['image_url'];
  /// True when the background was removed: the image is a cutout with alpha.
  bool get cutout => raw['images']?['processed'] == true;
  String? get brand => raw['brand'];
  String? get sizeLabel => raw['size_label'];
  String? get notes => raw['notes'];
  List<String> get styleTags => List<String>.from(raw['style_tags'] ?? []);
  List<String> get seasonTags => List<String>.from(raw['season_tags'] ?? []);
}

class OutfitPiece {
  OutfitPiece(this.role, this.roleLabel, this.item);
  final String role;
  final String roleLabel;
  final WardrobeItem item;
}

class Outfit {
  Outfit(this.raw)
    : pieces = (raw['items'] as List)
          .map((p) => OutfitPiece(p['role'], p['role_label'], WardrobeItem(Map<String, dynamic>.from(p['item']))))
          .toList();
  final Json raw;
  final List<OutfitPiece> pieces;
  String get id => raw['id'];
  String? get title => raw['title'];
  String? get occasion => raw['occasion'];
  String? get occasionLabel => raw['occasion_label'];
  String get status => raw['status'];
  double? get score => (raw['score'] as num?)?.toDouble();
  Json get signals => Map<String, dynamic>.from(raw['signals'] ?? {});
  Json get explanation => Map<String, dynamic>.from(raw['explanation'] ?? {});
  List<String> get why => List<String>.from(explanation['por_que_funciona'] ?? []);
  List<String> get conditions => List<String>.from(explanation['condicoes'] ?? []);
  List<Json> get swaps => List<Json>.from((explanation['trocas'] ?? []).map((e) => Map<String, dynamic>.from(e)));
  List<Json> get missing => List<Json>.from((explanation['faltando'] ?? []).map((e) => Map<String, dynamic>.from(e)));
  bool get weatherAdjusted => explanation['ajustado_ao_clima'] == true;
  Json? get ai => explanation['ai'] == null ? null : Map<String, dynamic>.from(explanation['ai']);
  Json? get weather => raw['weather'] == null ? null : Map<String, dynamic>.from(raw['weather']);
}

class WeatherInfo {
  WeatherInfo(this.raw);
  final Json raw;
  double get temp => (raw['temperature_c'] as num).toDouble();
  double? get min => (raw['min_c'] as num?)?.toDouble();
  double? get max => (raw['max_c'] as num?)?.toDouble();
  String get condition => raw['condition'];
  String get conditionLabel => raw['condition_label'];
  String get location => raw['location_label'];
  String get attribution => raw['attribution'];
  DateTime? get retrievedAt => DateTime.tryParse(raw['retrieved_at'] ?? '');
  int? get rainChance => raw['precipitation_probability'];
}
