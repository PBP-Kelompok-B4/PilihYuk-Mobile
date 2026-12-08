import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/models/product_catalog.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/catalog_send_web.dart'
    if (dart.library.io) 'package:pilihyuk_mobile/screens/product_catalog/catalog_send_io.dart';

/// A form-encoded catalog write, built before it is sent.
class CatalogWrite {
  const CatalogWrite(this.uri, this.headers, this.fields);
  final Uri uri;
  final Map<String, String> headers;
  final Map<String, String> fields;
}

/// HTTP status (null when the transport cannot report it) and decoded body.
typedef CatalogReply = ({int? status, dynamic data});
typedef CatalogSender = Future<CatalogReply> Function(
  CookieRequest request,
  CatalogWrite write,
);

// Django returns a 32-char secret or 64-char masked token, both alphanumeric.
final _csrfToken = RegExp(r'^(?:[A-Za-z0-9]{32}|[A-Za-z0-9]{64})$');

/// Django rejects HTTPS writes without a same-origin Referer, and
/// CookieRequest.post cannot add one, so native writes copy only the session
/// cookie header and add Referer and X-CSRFToken for this request alone.
CatalogWrite buildCatalogWrite(
  CookieRequest request,
  String root,
  String path,
  Map<String, String> fields,
  String token,
) {
  final base = Uri.parse(root.replaceFirst(RegExp(r'/+$'), ''));
  return CatalogWrite(
    Uri.parse('$base/api/v1/products/$path'),
    {
      if (request.headers['cookie'] case final cookie? when cookie.isNotEmpty)
        'cookie': cookie,
      'referer': '${base.origin}/',
      'x-csrftoken': token,
    },
    {...fields, 'csrfmiddlewaretoken': token},
  );
}

class CatalogApi {
  CatalogApi(this.request, {String root = baseUrl})
    : root = root.replaceFirst(RegExp(r'/+$'), '');
  final CookieRequest request;
  final String root;

  /// Replaces only the final send in tests; request construction stays real.
  @visibleForTesting
  static CatalogSender? debugSender;

  Future<dynamic> _get(String path, Map<String, String> params) {
    final uri = Uri.parse('$root$path').replace(queryParameters: params);
    return request.get(uri.toString()).timeout(const Duration(seconds: 15));
  }

  Future<Map<String, dynamic>> mutate(
    String path,
    Map<String, String> fields,
  ) async {
    final csrf = await _get('/api/v1/products/csrf/', {});
    final token = csrf is Map ? csrf['token'] : null;
    if (token is! String || !_csrfToken.hasMatch(token)) {
      throw const FormatException('Token sesi gagal dimuat.');
    }
    final write = buildCatalogWrite(request, root, path, fields, token);
    final reply = await (debugSender ?? sendCatalogWrite)(
      request,
      write,
    ).timeout(const Duration(seconds: 45));
    final data = checked(reply.data);
    if (reply.status case final status? when status < 200 || status > 299) {
      throw CatalogFailure('Permintaan gagal (HTTP $status).');
    }
    return data;
  }

  Map<String, dynamic> checked(dynamic data) {
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Respons tidak valid.');
    }
    if (data['error'] case final Map error) {
      final fields = data['fields'] as Map? ?? {};
      final lines = [
        for (final e in fields.entries)
          for (final item in e.value as List) '${e.key}: ${item['message']}',
      ];
      throw CatalogFailure([error['message'], ...lines].join('\n'));
    }
    if (data['detail'] != null) {
      throw CatalogFailure('Akses ditolak. Silakan masuk kembali.');
    }
    return data;
  }

  Future<Map<String, dynamic>> history(int page) async =>
      checked(await _get('/api/v1/products/history/', {'page': '$page'}));
  Future<CatalogPage> list({
    required String query,
    required int page,
    Map<String, String> filters = const {},
  }) async {
    final json = await _get('/api/v1/products/', {
      'q': query,
      'page': '$page',
      ...filters,
    });
    return CatalogPage.fromJson(json);
  }

  Future<Map<String, List<String>>> filters() async {
    final json = await _get('/api/v1/products/filters/', {});
    if (json is! Map) throw const FormatException('Invalid filter options');
    return {
      for (final key in ['category', 'brand', 'origin', 'nutrition_grade'])
        key: (json[key] as List).map((item) => item.toString()).toList(),
    };
  }

  Future<CatalogProduct> detail(int id) async {
    final json = await _get('/api/v1/products/$id/', {});
    if (json is! Map || json['error'] != null) {
      throw const FormatException('Invalid product detail');
    }
    return CatalogProduct.fromJson(Map<String, dynamic>.from(json));
  }
}

class CatalogFailure implements Exception {
  CatalogFailure(this.message);
  final String message;
  @override
  String toString() => message;
}
