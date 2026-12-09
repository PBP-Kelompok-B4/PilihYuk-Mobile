import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/api.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/models/recommendations.dart';

typedef RecommendationWrite = Future<({int status, dynamic data})> Function(
  CookieRequest request,
  String method,
  String url, [
  Object? body,
]);

class RecommendationApiException implements Exception {
  const RecommendationApiException(this.message);
  final String message;
}

class RecommendationApi {
  const RecommendationApi(this._request, {this.write = sendJson});

  final CookieRequest _request;
  final RecommendationWrite write;
  static const _root = '$baseUrl/api/v1/recommendations/';

  String _url([String path = '', Map<String, String>? params]) =>
      Uri.parse('$_root$path').replace(queryParameters: params).toString();

  Future<JsonObject> _get(String url) async {
    final data = await _request.get(url).timeout(const Duration(seconds: 20));
    if (data is! JsonObject) {
      throw const FormatException('Invalid server response');
    }
    if (data['detail'] is String) {
      throw RecommendationApiException(data['detail'] as String);
    }
    return data;
  }

  Future<RecommendationPageData<CommunityRecommendation>> list({
    required String query,
    required String sort,
    required int page,
  }) async => RecommendationPageData.fromJson(
    await _get(_url('', {'q': query, 'urutan': sort, 'page': '$page'})),
    CommunityRecommendation.fromJson,
  );

  Future<RecommendationPageData<RecommendationProduct>> products({
    required String query,
    required int page,
    int? sourceId,
  }) async => RecommendationPageData.fromJson(
    await _get(
      _url('products/', {
        'q': query,
        'page': '$page',
        if (sourceId != null) 'source_product': '$sourceId',
      }),
    ),
    RecommendationProduct.fromJson,
  );

  Future<CommunityRecommendation> detail(int id) async =>
      CommunityRecommendation.fromJson(await _get(_url('$id/')));

  Future<dynamic> _send(String method, String path, [Object? payload]) async {
    final response = await write(
      _request,
      method,
      _url(path),
      payload,
    ).timeout(const Duration(seconds: 25));
    if (response.status >= 200 && response.status < 300) return response.data;
    final data = response.data;
    if (data is Map) {
      if (data['detail'] case final String detail) {
        throw RecommendationApiException(detail);
      }
      final messages = <String>[
        for (final value in data.values)
          if (value is String)
            value
          else if (value is List)
            ...value.whereType<String>(),
      ];
      if (messages.isNotEmpty) {
        throw RecommendationApiException(messages.join('\n'));
      }
    }
    throw const RecommendationApiException(
      'Perubahan tidak berhasil disimpan.',
    );
  }

  Future<CommunityRecommendation> create(
    int sourceId,
    int replacementId,
    String reason,
  ) async => CommunityRecommendation.fromJson(
    await _send('POST', '', {
      'source_product': sourceId,
      'replacement_product': replacementId,
      'reason': reason,
    }) as JsonObject,
  );

  Future<CommunityRecommendation> edit(int id, String reason) async =>
      CommunityRecommendation.fromJson(
        await _send('PATCH', '$id/', {'reason': reason}) as JsonObject,
      );

  Future<void> delete(int id) async {
    await _send('DELETE', '$id/');
  }

  Future<CommunityRecommendation> vote(int id, int? value) async =>
      CommunityRecommendation.fromJson(
        await _send(
          value == null ? 'DELETE' : 'PUT',
          '$id/vote/',
          value == null ? null : {'value': value},
        ) as JsonObject,
      );
}
