import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/config.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/catalog_api.dart';

// Run explicitly with flutter test tool/local_session_test.dart and API_BASE_URL.
// The account and server must belong to a disposable local integration copy.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('session login and catalog requests over loopback HTTP', () async {
    expect(baseUrl, 'http://127.0.0.1:18763');
    HttpOverrides.global = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/shared_preferences'),
          (call) async => call.method == 'getAll' ? <String, Object>{} : true,
        );
    final session = CookieRequest();
    final api = CatalogApi(session);
    final login = await session.login('$baseUrl/api/v1/auth/login/', {
      'username': 'catalog-local',
      'password': 'LocalTest421',
    });
    expect(login['status'], true);
    final product = await api.mutate('manual/', {
      'product_name': 'Uji lokal',
      'sodium_100g': '0',
    });
    final id = product['id'] as int;
    expect((await api.detail(id)).canDelete, true);
    expect((await api.history(1))['results'].first['product_id'], id);
    expect(
      (await api.mutate('$id/edit/', {
        'product_name': 'Uji revisi',
      }))['product_name'],
      'Uji revisi',
    );
    expect((await api.mutate('$id/delete/', {}))['deleted'], true);
    await session.logout('$baseUrl/api/v1/auth/logout/');
    await expectLater(api.history(1), throwsA(isA<CatalogFailure>()));
  });
}
