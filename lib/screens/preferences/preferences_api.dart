import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/api.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/models/preferences.dart';

class PreferencesException implements Exception {
  const PreferencesException(this.message);
  final String message;
}

class PreferencesApi {
  PreferencesApi(this.request);

  final CookieRequest request;
  static const _timeout = Duration(seconds: 15);

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl/api/v1/preferences/$path')
          .replace(queryParameters: query);

  Map<String, Object> _draft(List<PreferenceDraft> rows) => {
    'preferences': rows.map((row) => row.toJson()).toList(),
  };

  Future<List<PreferenceDraft>> preferences() async {
    final data = await _get('');
    if (data is! List) throw _failure(data);
    return [for (final row in data) PreferenceDraft.fromSaved(_object(row))];
  }

  Future<List<PreferenceDraft>> saveDraft(List<PreferenceDraft> rows) async {
    final data = await _write('POST', 'draft/', _draft(rows));
    if (data is! List) throw _failure(data);
    return [for (final row in data) PreferenceDraft.fromSaved(_object(row))];
  }

  Future<CombinedPreview> preview(List<PreferenceDraft> rows) async =>
      CombinedPreview.fromJson(
        _object(await _write('POST', 'preview/combined/', _draft(rows))),
      );

  Future<DecisionHistory> history(
    Map<String, String> filters,
    int page,
  ) async => DecisionHistory.fromJson(
    _object(await _get('decisions/history/', {...filters, 'page': '$page'})),
  );

  Future<String> export(Map<String, String> filters) async =>
      _object(await _get('decisions/export/', filters))['csv'] as String;

  Future<DecisionOptions> options({int? shelf, String query = ''}) async =>
      DecisionOptions.fromJson(
        _object(
          await _get('decisions/options/', {
            if (shelf != null) 'shelf': '$shelf',
            if (query.isNotEmpty) 'q': query,
          }),
        ),
      );

  Future<void> saveDecision({
    int? id,
    int? product,
    int? shelf,
    Set<int> compared = const {},
    required String note,
  }) async {
    await _write(
      id == null ? 'POST' : 'PATCH',
      id == null ? 'decisions/' : 'decisions/$id/',
      {
        if (id == null) 'product_id': product,
        if (id == null && shelf != null) 'shelf_id': shelf,
        if (id == null && compared.isNotEmpty)
          'compared_product_ids': compared.toList(),
        'note': note,
      },
    );
  }

  Future<void> removeDecision(int id) async =>
      _write('DELETE', 'decisions/$id/');

  Future<void> removeDecisions(Set<int> ids) async =>
      _write('POST', 'decisions/bulk-delete/', {'ids': ids.toList()});

  Future<dynamic> _get(String path, [Map<String, String>? query]) async =>
      request.get(_uri(path, query).toString()).timeout(_timeout);

  Future<void>? _csrfRefresh;

  Future<void> _ensureCsrf() async {
    await request.init();
    if (request.cookies['csrftoken'] != null) return;
    final refresh = _csrfRefresh ??= _loadCsrf();
    try {
      await refresh;
    } finally {
      if (identical(_csrfRefresh, refresh)) _csrfRefresh = null;
    }
  }

  Future<void> _loadCsrf() async {
    try {
      // CookieRequest stores the cookies before attempting to decode the HTML.
      await request.get('$baseUrl/preferensi/').timeout(_timeout);
    } on FormatException {
      // The HTML body is unused.
    }
    if (request.cookies['csrftoken'] == null) {
      throw const PreferencesException('Sesi tidak siap. Silakan masuk ulang.');
    }
  }

  Future<dynamic> _write(String method, String path, [Object? payload]) async {
    if (!kIsWeb) await _ensureCsrf();
    final result = await sendJson(
      request,
      method,
      _uri(path).toString(),
      payload,
    ).timeout(_timeout);
    if (result.status < 200 || result.status >= 300) {
      throw _failure(result.data, result.status);
    }
    return result.data;
  }

  Map<String, dynamic> _object(dynamic data) {
    if (data is! Map<String, dynamic>) throw _failure(data);
    if (data.containsKey('detail')) throw _failure(data);
    return data;
  }

  PreferencesException _failure(dynamic data, [int? status]) {
    if (status == 429) {
      return const PreferencesException(
        'Tunggu sebentar sebelum mencoba lagi.',
      );
    }
    if (status == 401 || status == 403) {
      return const PreferencesException(
        'Akses ditolak. Silakan masuk kembali.',
      );
    }
    if (data is Map<String, dynamic>) {
      for (final value in data.values) {
        if (value is String) return PreferencesException(value);
        if (value is List && value.isNotEmpty && value.first is String) {
          return PreferencesException(value.first as String);
        }
      }
    }
    return const PreferencesException('Permintaan tidak dapat diproses.');
  }

  static String message(Object error) => error is PreferencesException
      ? error.message
      : 'Permintaan gagal. Periksa koneksi dan coba lagi.';
}
