import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/config.dart';

// CookieRequest stores Django's csrftoken cookie but never sends it back as a header,
// and Django checks the Referer on HTTPS writes. Browsers set the Referer themselves.
Map<String, String> writeHeaders(CookieRequest request) => {
      ...request.headers,
      'Content-Type': 'application/json; charset=UTF-8',
      if (!kIsWeb) 'Referer': '$baseUrl/',
      if (request.cookies['csrftoken'] case final token?) 'X-CSRFToken': token.value,
    };

/// Sends a POST, PUT, PATCH or DELETE to a session-authenticated endpoint.
/// `data` is null for an empty reply (204). A non-JSON reply throws FormatException.
Future<({int status, dynamic data})> sendJson(
    CookieRequest request, String method, String url, [Object? body]) async {
  await request.init();
  final client = http.Client();
  try {
    final headers = writeHeaders(request);
    if (kIsWeb) {
      // In a browser Dart cannot read Django's cookies: the browser sends the session,
      // and the server hands out the CSRF token.
      (client as dynamic).withCredentials = true;
      final csrf = await client.get(Uri.parse('$baseUrl/api/v1/products/csrf/'));
      headers['X-CSRFToken'] = jsonDecode(csrf.body)['token'];
    }
    final send = http.Request(method, Uri.parse(url))
      ..headers.addAll(headers)
      ..body = body == null ? '' : jsonEncode(body);
    final response =
        await client.send(send).then(http.Response.fromStream).timeout(const Duration(seconds: 20));
    return (
      status: response.statusCode,
      data: response.body.isEmpty ? null : jsonDecode(response.body),
    );
  } finally {
    client.close();
  }
}
