class CatalogProduct {
  const CatalogProduct({
    required this.id,
    required this.name,
    required this.brand,
    required this.quantity,
    required this.imageUrl,
    required this.nutritionGrade,
    required this.environmentalGrade,
    required this.environmentalEstimated,
    required this.novaGroup,
    required this.energy,
    required this.protein,
    required this.sugar,
    required this.category,
    required this.ingredients,
    required this.fields,
  });

  final int id;
  final String name,
      brand,
      quantity,
      imageUrl,
      nutritionGrade,
      environmentalGrade,
      category,
      ingredients;
  final bool environmentalEstimated;
  final int? novaGroup;
  final double? energy, protein, sugar;
  // The API retains every model field; optional values stay nullable.
  final Map<String, dynamic> fields;

  String value(String key) =>
      fields[key] is String ? fields[key] as String : '';
  double? nutrient(String key) =>
      fields[key] is num ? (fields[key] as num).toDouble() : null;
  bool get canEdit => fields['can_edit'] == true;
  bool get canDelete => fields['can_delete'] == true;
  bool get halalLabeled => fields['halal_labeled'] == true;

  /// Display labels for a tag list (allergens, packaging_tags, labels_tags).
  /// The raw tags stay in [fields] for editing.
  List<String> tagLabels(String key) {
    final raw = fields[key];
    if (raw is! List) return const [];
    final names = key == 'allergens'
        ? _allergenNames
        : key == 'packaging_tags'
        ? _packagingNames
        : _labelNames;
    final labels = <String>[];
    for (final tag in raw) {
      if (tag is! String) continue;
      final label = readableTag(tag, names);
      if (label.isNotEmpty && !labels.contains(label)) labels.add(label);
    }
    return labels;
  }

  factory CatalogProduct.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! int || json['product_name'] is! String) {
      throw const FormatException('Invalid product data');
    }
    String string(String key) => json[key] is String ? json[key] as String : '';
    double? number(String key) =>
        (json[key] is num) ? (json[key] as num).toDouble() : null;
    return CatalogProduct(
      id: id,
      name: string('product_name'),
      brand: string('brand'),
      quantity: string('quantity'),
      imageUrl: string('image_url'),
      nutritionGrade: string('nutrition_grade'),
      environmentalGrade: string('environmental_grade'),
      environmentalEstimated: json['environmental_is_estimated'] == true,
      novaGroup: json['nova_group'] is int ? json['nova_group'] as int : null,
      energy: number('energy_kcal_100g'),
      protein: number('proteins_100g'),
      sugar: number('sugars_100g'),
      category: string('category'),
      ingredients: string('ingredients_text'),
      fields: json,
    );
  }
}

/// Turns an Open Food Facts tag such as `en:sesame-seeds` or `fr:pot-plastique`
/// into a readable label. Known slugs are translated; free text after the
/// language prefix (`en:Ekstrak Malt`) is kept; `none` is dropped.
/// Dropdown-safe options: trimmed, non-empty and without duplicates.
List<String> uniqueChoices(Iterable<String> raw) => [
  ...{
    for (final value in raw)
      if (value.trim().isNotEmpty) value.trim(),
  },
];

String readableTag(String tag, [Map<String, String> names = const {}]) {
  final text = tag.trim().replaceFirst(RegExp(r'^[a-z]{2,3}:'), '').trim();
  final slug = text.toLowerCase();
  if (slug.isEmpty || slug == 'none') return '';
  if (names[slug] case final name?) return name;
  if (text != slug) return text;
  final words = slug.replaceAll(RegExp(r'[-_]+'), ' ').trim();
  return words.isEmpty ? '' : words[0].toUpperCase() + words.substring(1);
}

const _allergenNames = {
  'milk': 'Susu',
  'gluten': 'Gluten',
  'soybeans': 'Kedelai',
  'eggs': 'Telur',
  'nuts': 'Kacang pohon',
  'peanuts': 'Kacang tanah',
  'sesame-seeds': 'Wijen',
  'fish': 'Ikan',
  'crustaceans': 'Krustasea',
  'molluscs': 'Moluska',
  'celery': 'Seledri',
  'mustard': 'Mustard',
  'lupin': 'Lupin',
  'sulphur-dioxide-and-sulphites': 'Sulfit',
  'lait': 'Susu',
};

const _packagingNames = {
  'plastic': 'Plastik',
  'cardboard': 'Karton',
  'paper': 'Kertas',
  'paper-or-cardboard': 'Kertas atau karton',
  'glass': 'Kaca',
  'metal': 'Logam',
  'aluminium': 'Aluminium',
  'can': 'Kaleng',
  'bottle': 'Botol',
  'brick': 'Kemasan karton (brick)',
  'box': 'Kotak',
  'bag': 'Kantong',
  'sachet': 'Sachet',
  'container': 'Wadah',
  'fresh': 'Segar',
  'pet-polyethylene-terephthalate': 'PET',
  'film-plastique': 'Plastik film',
  'pot-plastique': 'Pot plastik',
  'materiau-composite': 'Bahan komposit',
};

const _labelNames = {
  'halal': 'Halal',
  'vegetarian': 'Vegetarian',
  'vegan': 'Vegan',
  'no-preservatives': 'Tanpa pengawet',
  'no-gluten': 'Bebas gluten',
  'sni': 'SNI',
  'bpom-ri': 'BPOM RI',
  'green-dot': 'Green Dot',
  'fsc': 'FSC',
  'fsc-mix': 'FSC Mix',
  'made-in-france': 'Buatan Prancis',
};

class CatalogPage {
  const CatalogPage({
    required this.count,
    required this.page,
    required this.pageSize,
    required this.products,
  });
  final int count, page, pageSize;
  final List<CatalogProduct> products;

  factory CatalogPage.fromJson(dynamic json) {
    if (json is! Map ||
        json['count'] is! int ||
        json['page'] is! int ||
        json['page_size'] is! int ||
        (json['page_size'] as int) <= 0 ||
        json['results'] is! List) {
      throw const FormatException('Invalid catalog response');
    }
    return CatalogPage(
      count: json['count'] as int,
      page: json['page'] as int,
      pageSize: json['page_size'] as int,
      products: (json['results'] as List).map((item) {
        if (item is! Map) throw const FormatException('Invalid product');
        return CatalogProduct.fromJson(Map<String, dynamic>.from(item));
      }).toList(),
    );
  }
}
