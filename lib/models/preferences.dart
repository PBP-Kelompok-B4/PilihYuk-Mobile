class PreferenceDraft {
  const PreferenceDraft({
    required this.nutrient,
    required this.active,
    required this.direction,
    required this.weight,
  });

  factory PreferenceDraft.fromSaved(Map<String, dynamic> json) =>
      PreferenceDraft(
        nutrient: json['nutrient'] as String,
        active: true,
        direction: json['direction'] as String,
        weight: json['weight'] as int,
      );

  final String nutrient;
  final bool active;
  final String direction;
  final int weight;

  PreferenceDraft copyWith({bool? active, String? direction, int? weight}) =>
      PreferenceDraft(
        nutrient: nutrient,
        active: active ?? this.active,
        direction: direction ?? this.direction,
        weight: weight ?? this.weight,
      );

  Map<String, dynamic> toJson() => {
    'nutrient': nutrient,
    'active': active,
    'direction': direction,
    'weight': weight,
  };
}

class Decision {
  const Decision({
    required this.id,
    required this.productName,
    required this.brand,
    required this.shelfName,
    required this.note,
    required this.createdAt,
    required this.imageUrl,
    this.comparedCount,
    this.shelfId,
    this.productId,
    this.quantity = '',
  });

  factory Decision.fromJson(Map<String, dynamic> json) => Decision(
    id: json['id'] as int,
    productName: json['product_name'] as String,
    brand: json['brand'] as String? ?? '',
    shelfName: json['shelf_name'] as String,
    note: json['note'] as String,
    // The API filters and exports dates in the Django server's UTC time zone.
    createdAt: DateTime.parse(json['created_at'] as String),
    imageUrl: json['image_url'] as String? ?? '',
    comparedCount: json['compared_product_count'] as int?,
    shelfId: json['shelf_id'] as int?,
    productId: json['product_id'] as int?,
    quantity: json['quantity'] as String? ?? '',
  );

  final int id;
  final String productName;
  final String brand;
  final String shelfName;
  final String note;
  final DateTime createdAt;
  final String imageUrl;
  final int? comparedCount;
  final int? shelfId;
  final int? productId;
  final String quantity;
}

typedef Selection = ({int id, String name, String brand});

Selection selectionFromJson(Map<String, dynamic> json) => (
  id: json['id'] as int,
  name: json['name'] as String,
  brand: json['brand'] as String? ?? '',
);

typedef PreviewValue = ({String label, num? value, String unit});

class PreviewSample {
  PreviewSample.fromJson(Map<String, dynamic> json)
    : name = json['name'] as String,
      values = [
        for (final row in json['values'] as List)
          (
            label: row['label'] as String,
            value: row['value'] as num?,
            unit: row['unit'] as String,
          ),
      ];

  final String name;
  final List<PreviewValue> values;
}

class CombinedPreview {
  CombinedPreview.fromJson(Map<String, dynamic> json)
    : state = json['state'] as String,
      rankedCount = json['ranked_count'] as int,
      totalActive = json['total_active'] as int,
      samples = [
        for (final row in json['samples'] as List)
          PreviewSample.fromJson(row as Map<String, dynamic>),
      ];

  final String state;
  final int rankedCount;
  final int totalActive;
  final List<PreviewSample> samples;
}

class DecisionHistory {
  DecisionHistory.fromJson(Map<String, dynamic> json)
    : items = [
        for (final row in json['items'] as List)
          Decision.fromJson(row as Map<String, dynamic>),
      ],
      page = json['page'] as int,
      pages = json['pages'] as int,
      total = json['summary']['total'] as int,
      shelfCount = json['summary']['shelves'] as int,
      productCount = json['summary']['products'] as int,
      notices = List<String>.from(json['notices'] as List),
      shelves = [
        for (final row in json['shelves'] as List)
          selectionFromJson(row as Map<String, dynamic>),
      ];

  final List<Decision> items;
  final int page;
  final int pages;
  final int total;
  final int shelfCount;
  final int productCount;
  final List<String> notices;
  final List<Selection> shelves;
}

class DecisionOptions {
  static const productLimit = 30;

  DecisionOptions.fromJson(Map<String, dynamic> json)
    : products = [
        for (final row in json['products'] as List)
          selectionFromJson(row as Map<String, dynamic>),
      ],
      shelves = [
        for (final row in json['shelves'] as List)
          selectionFromJson(row as Map<String, dynamic>),
      ];

  final List<Selection> products;
  final List<Selection> shelves;
}
