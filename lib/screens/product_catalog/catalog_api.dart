import 'dart:async';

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
    final CatalogReply reply;
    try {
      reply = await (debugSender ?? sendCatalogWrite)(
        request,
        write,
      ).timeout(const Duration(seconds: 45));
    } on TimeoutException {
      // The server may still have applied the write: never retry it blindly.
      throw CatalogFailure(
        'Waktu tunggu habis. Perubahan mungkin sudah tersimpan; '
        'periksa katalog sebelum mencoba lagi.',
        id: 'write_timeout',
      );
    }
    // An HTML or empty error page (proxy, crash) still has a useful status.
    if (reply.status case final status? when status >= 400) {
      if (reply.data is! Map) {
        throw CatalogFailure(_statusMessage(status), status: status);
      }
    }
    final data = checked(reply.data, status: reply.status);
    if (reply.status case final status? when status < 200 || status > 299) {
      throw CatalogFailure(_statusMessage(status), status: status);
    }
    return data;
  }

  /// Maps the catalog's JSON error conventions to [CatalogFailure]. [status]
  /// is only known for native writes; reads and Web writes pass null.
  Map<String, dynamic> checked(dynamic data, {int? status}) {
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Respons tidak valid.');
    }
    // Domain views: {"error": {"id", "message"}, "fields"?}.
    if (data['error'] case final Map error) {
      final fields = data['fields'] as Map? ?? {};
      final lines = [
        for (final e in fields.entries)
          if (e.value is List)
            for (final item in e.value as List)
              '${e.key}: ${item is Map ? item['message'] : item}',
      ];
      throw CatalogFailure(
        [error['message'] ?? _statusMessage(status), ...lines].join('\n'),
        id: error['id'] is String ? error['id'] as String : null,
        status: status,
      );
    }
    // DRF replies: {"detail": "..."}, mostly CSRF rejections.
    if (data['detail'] case final detail?) {
      final text = detail.toString();
      if (text.startsWith('CSRF Failed')) {
        throw CatalogFailure(
          'Verifikasi keamanan gagal. Muat ulang halaman lalu coba lagi.',
          id: 'csrf_failed',
          status: status,
        );
      }
      final login = status == 401 || text.contains('credentials');
      throw CatalogFailure(
        login
            ? 'Silakan masuk terlebih dahulu.'
            : status == null
            ? 'Permintaan ditolak server.'
            : _statusMessage(status),
        id: login ? 'authentication_required' : null,
        status: status,
      );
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
    return CatalogPage.fromJson(checked(json));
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
    return CatalogProduct.fromJson(checked(json));
  }
}

String _statusMessage(int? status) => switch (status) {
  401 => 'Silakan masuk terlebih dahulu.',
  403 => 'Anda tidak memiliki izin untuk tindakan ini.',
  404 => 'Produk tidak ditemukan.',
  409 => 'Produk tidak dapat diubah karena konflik data.',
  422 => 'Data tidak dapat diproses.',
  429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
  final s? when s >= 500 => 'Server sedang bermasalah. Coba lagi nanti.',
  final s? => 'Permintaan gagal (HTTP $s).',
  null => 'Permintaan gagal.',
};

class CatalogFailure implements Exception {
  CatalogFailure(this.message, {this.id, this.status});
  final String message;

  /// The server's error id (`authentication_required`, `product_in_use`, ...).
  final String? id;

  /// HTTP status when the transport exposes it (native writes only).
  final int? status;

  bool get needsLogin => id == 'authentication_required' || status == 401;
  @override
  String toString() => message;
}

/// One user-facing message for any catalog failure: server errors keep their
/// own text, everything else is classified without inventing a status.
String catalogErrorText(Object error) => switch (error) {
  CatalogFailure(:final message) => message,
  TimeoutException() => 'Server tidak merespons. Coba lagi.',
  FormatException() => 'Respons server tidak valid. Coba lagi.',
  _ => 'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.',
};
