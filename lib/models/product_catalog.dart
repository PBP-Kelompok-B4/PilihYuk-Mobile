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
