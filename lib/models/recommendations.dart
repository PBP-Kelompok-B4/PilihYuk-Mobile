typedef JsonObject = Map<String, dynamic>;

class RecommendationProduct {
  const RecommendationProduct({
    required this.id,
    required this.name,
    required this.brand,
    required this.category,
    required this.nutritionGrade,
    required this.environmentalGrade,
    required this.novaGroup,
  });

  factory RecommendationProduct.fromJson(JsonObject json) =>
      RecommendationProduct(
        id: json['id'] as int,
        name: json['name'] as String,
        brand: json['brand'] as String,
        category: json['category'] as String,
        nutritionGrade: json['nutrition_grade'] as String,
        environmentalGrade: json['environmental_grade'] as String,
        novaGroup: json['nova_group'] as int?,
      );

  final int id;
  final String name, brand, category, nutritionGrade, environmentalGrade;
  final int? novaGroup;

  String get title => name.isEmpty ? 'Produk tanpa nama' : name;

  static String _grade(String value) => switch (value) {
    '' || 'unknown' || 'not-applicable' => '—',
    'a-plus' => 'A+',
    _ => value.toUpperCase(),
  };

  String get metrics =>
      'Nutri-Score ${_grade(nutritionGrade)} · '
      'Green-Score ${_grade(environmentalGrade)} · NOVA ${novaGroup ?? '—'}';
}

class CommunityRecommendation {
  const CommunityRecommendation({
    required this.id,
    required this.source,
    required this.replacement,
    required this.reason,
    required this.agreeCount,
    required this.neutralCount,
    required this.disagreeCount,
    required this.score,
    required this.viewerVote,
    required this.isOwner,
    required this.canVote,
    required this.createdAt,
    required this.updatedAt,
  });

  factory CommunityRecommendation.fromJson(JsonObject json) =>
      CommunityRecommendation(
        id: json['id'] as int,
        source: RecommendationProduct.fromJson(
          json['source_product'] as JsonObject,
        ),
        replacement: RecommendationProduct.fromJson(
          json['replacement_product'] as JsonObject,
        ),
        reason: json['reason'] as String,
        agreeCount: json['agree_count'] as int,
        neutralCount: json['neutral_count'] as int,
        disagreeCount: json['disagree_count'] as int,
        score: json['score'] as int,
        viewerVote: json['viewer_vote'] as int?,
        isOwner: json['is_owner'] as bool,
        canVote: json['can_vote'] as bool,
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.parse(json['updated_at'] as String),
      );

  final int id, agreeCount, neutralCount, disagreeCount, score;
  final int? viewerVote;
  final RecommendationProduct source, replacement;
  final String reason;
  final bool isOwner, canVote;
  final DateTime createdAt, updatedAt;

  String get title => '${source.title} → ${replacement.title}';
}

class RecommendationPageData<T> {
  const RecommendationPageData(this.results, this.page, this.numPages);

  factory RecommendationPageData.fromJson(
    JsonObject json,
    T Function(JsonObject) parse,
  ) => RecommendationPageData(
    (json['results'] as List).map((item) => parse(item as JsonObject)).toList(),
    json['page'] as int,
    json['num_pages'] as int,
  );

  final List<T> results;
  final int page, numPages;
}
