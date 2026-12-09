/// Turns a DRF error body ({"errors": {field: [..]}}, {"detail": ".."} or {field: [..]}) into one line.
String apiError(dynamic data) {
  if (data is! Map) return 'Terjadi kesalahan. Coba lagi.';
  if (data['detail'] != null) return data['detail'].toString();
  final errors = data['errors'] is Map ? data['errors'] as Map : data;
  final text = [for (final v in errors.values) ...(v is List ? v : [v])].join(' ');
  return text.isEmpty ? 'Terjadi kesalahan. Coba lagi.' : text;
}

class Shelf {
  final int id;
  final String name;
  final String storeContext;
  final String description;
  final String notes;
  final bool isPrivate;
  final String owner;
  final int itemCount;
  final int saveCount;
  final List<String> images;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Null when the API did not say (detail pages, guests).
  final bool? saved;
  final bool? own;

  Shelf.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        name = json['name'],
        storeContext = json['store_context'],
        description = json['description'],
        notes = json['notes'] ?? '',
        isPrivate = json['is_private'] ?? false,
        owner = json['owner'],
        itemCount = json['item_count'],
        saveCount = json['save_count'],
        images = List<String>.from(json['images'] ?? const []),
        createdAt = DateTime.tryParse(json['created_at'] ?? '')?.toLocal(),
        updatedAt = DateTime.tryParse(json['updated_at'] ?? '')?.toLocal(),
        saved = json['saved'],
        own = json['own'],
        _json = json;

  final Map<String, dynamic> _json;

  /// A copy that says whether the viewer saved it (Shelf Saya lists only saved shelves there).
  Shelf withSaved(bool value) => Shelf.fromJson({..._json, 'saved': value});
}

const _months = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September',
  'Oktober', 'November', 'Desember'];

/// "8 Desember 2026", or "-" when the date is missing.
String tanggal(DateTime? d) => d == null ? '-' : '${d.day} ${_months[d.month - 1]} ${d.year}';

/// True when some compared product misses data that the correction queue can fill.
bool needsData(List<ComparisonRow> rows) =>
    rows.any((r) => r.cells.any((c) => c.isEmpty || c.value == 'unknown'));

class ShelfProduct {
  final int id;
  final String name;
  final String brand;
  final String quantity;
  final String imageUrl;
  final bool inShelf;

  ShelfProduct.fromJson(Map<String, dynamic> json)
      : id = json['id'],
        name = json['name'],
        brand = json['brand'] ?? '',
        quantity = json['quantity'] ?? '',
        imageUrl = json['image_url'] ?? '',
        inShelf = json['in_shelf'] ?? false;
}

class ComparisonCell {
  final dynamic value;
  final bool best;
  final int productId;

  /// The system's Green-Score estimate, shown only when the official grade is missing.
  final String estimate;

  ComparisonCell.fromJson(Map<String, dynamic> json)
      : value = json['value'],
        best = json['best'] ?? false,
        productId = json['product_id'],
        estimate = json['estimate'] ?? '';

  bool get isEmpty => value == null || value == '';
}

class ComparisonRow {
  final String label;
  final String kind;
  final String unit;
  final bool preferred;
  final String? field;
  final String direction;
  final List<ComparisonCell> cells;

  ComparisonRow.fromJson(Map<String, dynamic> json)
      : label = json['label'],
        kind = json['kind'],
        unit = json['unit'] ?? '',
        preferred = json['preferred'] ?? false,
        field = json['field'],
        direction = json['direction'] ?? '',
        cells = [for (final c in json['cells']) ComparisonCell.fromJson(c)];

  /// The correction form fields for this cell, or null when it has nothing to correct.
  /// Same rule as the web table: an empty value opens the row's field, "unknown" opens an empty form.
  List<String>? correctionFields(ComparisonCell cell) {
    if (cell.isEmpty) return field == null ? null : [field!];
    return cell.value == 'unknown' && cell.estimate.isEmpty ? const [] : null;
  }

  /// The tag under a best number, as in the design: "Tertinggi" or "Terendah". Grades get no tag.
  String? bestTag(ComparisonCell cell) {
    if (!cell.best || cell.value is! num) return null;
    return direction == 'max' ? 'Tertinggi' : 'Terendah';
  }

  String display(ComparisonCell cell) {
    final value = cell.value;
    if (cell.isEmpty) return 'Tidak diketahui';
    if (value is String && kind != 'nutri' && kind != 'green') {
      if (value == 'unknown') return 'Tidak diketahui';
      if (value == 'not-applicable') return 'Tidak berlaku';
    }
    if (cell.estimate.isNotEmpty) return '${grade(cell.estimate)} · Estimasi';
    if (kind == 'nova') return 'NOVA $value';
    if (kind == 'nutri' || kind == 'green') return grade(value.toString());
    if (value is num && unit.isNotEmpty) return '$value $unit';
    final text = value.toString();
    return kind == 'text' && text.isNotEmpty ? text[0].toUpperCase() + text.substring(1) : text;
  }
}

/// A grade as the web shows it: "a-plus" is A+, "unknown" is "Tidak diketahui" and "not-applicable" is "Tidak berlaku".
String grade(String value) => switch (value) {
      'a-plus' => 'A+',
      'unknown' => 'Tidak diketahui',
      'not-applicable' => 'Tidak berlaku',
      _ => value.toUpperCase(),
    };

class ShelfDetail {
  final Shelf shelf;
  final List<ShelfProduct> products;
  final List<int> compared;
  final List<ComparisonRow> rows;
  final bool saved;
  final bool isOwner;

  ShelfDetail.fromJson(Map<String, dynamic> json)
      : shelf = Shelf.fromJson(json),
        products = [for (final p in json['products']) ShelfProduct.fromJson(p)],
        compared = List<int>.from(json['compared']),
        rows = [for (final r in json['rows']) ComparisonRow.fromJson(r)],
        saved = json['saved'] ?? false,
        isOwner = json['is_owner'] ?? false;

  /// The comparison table as CSV, with the values shown in the app.
  String toCsv() {
    String cell(Object? v) => '"${v.toString().replaceAll('"', '""')}"';
    return [
      ['Kriteria', for (final p in comparedProducts) p.name].map(cell).join(','),
      for (final r in rows) [r.label, for (final c in r.cells) r.display(c)].map(cell).join(','),
    ].join('\n');
  }

  List<ShelfProduct> get comparedProducts => [for (final id in compared) products.firstWhere((p) => p.id == id)];
}
