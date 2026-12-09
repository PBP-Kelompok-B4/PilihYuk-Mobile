import 'dart:convert';
import 'dart:io';

import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/catalog_api.dart';

/// Native catalog write: a one-off client so no shared CookieRequest state is
/// touched, and redirects are not followed so the session cookie stays on the
/// configured host.
Future<CatalogReply> sendCatalogWrite(
  CookieRequest request,
  CatalogWrite write,
) async {
  await request.init();
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final send = await client.postUrl(write.uri);
    send.followRedirects = false;
    write.headers.forEach(send.headers.set);
    final body = utf8.encode(Uri(queryParameters: write.fields).query);
    send.headers.contentType = ContentType(
      'application',
      'x-www-form-urlencoded',
      charset: 'utf-8',
    );
    send.contentLength = body.length;
    send.add(body);
    final response = await send.close();
    final text = await response.transform(utf8.decoder).join();
    Object? data;
    try {
      data = text.isEmpty ? null : jsonDecode(text);
    } on FormatException {
      data = null; // an HTML error page: the status code still tells the story
    }
    return (status: response.statusCode, data: data);
  } finally {
    client.close(force: true);
  }
}
