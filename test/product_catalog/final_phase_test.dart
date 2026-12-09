import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/models/product_catalog.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/catalog_api.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart';
import 'package:provider/provider.dart';

const token =
    'Ab3dEf6hIj9lMn2pQr5tUv8xYz1bCd4fGh7jKl0nOp3rSt6vWx9zAb2dEf5hIj8l';

class TokenSession extends CookieRequest {
  TokenSession() {
    headers['cookie'] = 'sessionid=s;csrftoken=c';
    loggedIn = true;
  }
  @override
  Future<dynamic> get(String url) async => {'token': token};
}

/// Catalog list, filter and detail replies (synthetic test data).
class ListSession extends CookieRequest {
  ListSession(this.detail);
  final Map<String, dynamic> detail;
  List<String> brands = ['Merek Uji'];
  int listCalls = 0;
  @override
  Future<dynamic> get(String url) async {
    final path = Uri.parse(url).path;
    if (path.endsWith('csrf/')) return {'token': token};
    if (path.endsWith('filters/')) {
      return {
        'category': ['Susu', 'Susu', ''],
        'brand': brands,
        'origin': [],
        'nutrition_grade': ['a'],
      };
    }
    if (path == '/api/v1/products/') {
      listCalls++;
      return {
        'count': 2,
        'page': 1,
        'page_size': 12,
        'results': [
          {'id': 1, 'product_name': 'Produk Satu'},
          {'id': 2, 'product_name': 'Produk Dua'},
        ],
      };
    }
    return detail;
  }
}

Future<void> pumpCatalog(WidgetTester tester, CookieRequest session) async {
  await tester.pumpWidget(
    Provider<CookieRequest>.value(
      value: session,
      child: const MaterialApp(home: ProductCatalogPage()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => CatalogApi.debugSender = null);

  group('T5 error mapping', () {
    final api = CatalogApi(CookieRequest());

    test('backend error envelope keeps id, status and field messages', () {
      try {
        api.checked({
          'error': {'id': 'validation_error', 'message': 'Data tidak valid.'},
          'fields': {
            'product_name': ['Wajib diisi.'],
          },
        }, status: 400);
        fail('no failure');
      } on CatalogFailure catch (e) {
        expect(e.id, 'validation_error');
        expect(e.status, 400);
        expect(e.message, contains('Data tidak valid.'));
        expect(e.message, contains('Wajib diisi.'));
      }
    });

    test('DRF CSRF and login rejections get actionable messages', () {
      expect(
        () => api.checked({'detail': 'CSRF Failed: Referer checking failed.'}),
        throwsA(
          isA<CatalogFailure>()
              .having((e) => e.id, 'id', 'csrf_failed')
              .having((e) => e.needsLogin, 'needsLogin', isFalse),
        ),
      );
      expect(
        () => api.checked({
          'detail': 'Authentication credentials were not provided.',
        }),
        throwsA(
          isA<CatalogFailure>().having((e) => e.needsLogin, 'login', isTrue),
        ),
      );
    });

    test('non-JSON failures map to readable text by status', () async {
      for (final (status, text) in [
        (403, 'izin'),
        (404, 'tidak ditemukan'),
        (429, 'Terlalu banyak'),
        (503, 'Server sedang bermasalah'),
      ]) {
        CatalogApi.debugSender = (_, _) async => (status: status, data: null);
        await expectLater(
          CatalogApi(TokenSession()).mutate('manual/', {}),
          throwsA(
            isA<CatalogFailure>()
                .having((e) => e.status, 'status', status)
                .having((e) => e.message, 'message', contains(text)),
          ),
        );
      }
    });

    testWidgets('a stalled write times out with a check-before-retry message', (
      tester,
    ) async {
      CatalogApi.debugSender = (_, _) => Completer<CatalogReply>().future;
      Object? error;
      CatalogApi(TokenSession()).mutate('manual/', {}).catchError((Object e) {
        error = e;
        return <String, dynamic>{};
      });
      await tester.pump(const Duration(seconds: 44));
      expect(error, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(
        error,
        isA<CatalogFailure>()
            .having((e) => e.id, 'id', 'write_timeout')
            .having((e) => e.message, 'message', contains('periksa katalog')),
      );
    });

    test('catalogErrorText never leaks raw exceptions', () {
      expect(catalogErrorText(CatalogFailure('Pesan')), 'Pesan');
      expect(
        catalogErrorText(TimeoutException('x')),
        contains('tidak merespons'),
      );
      expect(
        catalogErrorText(const FormatException('x')),
        contains('tidak valid'),
      );
      expect(catalogErrorText(Exception('socket')), contains('koneksi'));
    });
  });

  group('T6 readable tags', () {
    test('readableTag strips language prefixes and translates', () {
      expect(readableTag('en:plastic'), 'Plastic');
      expect(readableTag('en:none'), '');
      expect(readableTag('en:Ekstrak Malt'), 'Ekstrak Malt');
      expect(
        readableTag('fr:pot-plastique', {'pot-plastique': 'Pot plastik'}),
        'Pot plastik',
      );
    });

    test('tagLabels translates, dedupes and skips non-strings', () {
      final product = CatalogProduct.fromJson({
        'id': 1,
        'product_name': 'Uji',
        'allergens': ['en:milk', 'en:Lait', 'en:none', 3],
        'packaging_tags': ['en:plastic', 'fr:pot-plastique'],
        'labels_tags': 'en:halal',
      });
      expect(product.tagLabels('allergens'), ['Susu']);
      expect(product.tagLabels('packaging_tags'), ['Plastik', 'Pot plastik']);
      expect(product.tagLabels('labels_tags'), isEmpty);
    });

    testWidgets('detail hides raw contributor ids', (tester) async {
      final session = ListSession({
        'id': 1,
        'product_name': 'Produk Satu',
        'source': 'manual',
        'added_by': 42,
        'can_delete': false,
        'allergens': ['en:milk'],
      });
      await pumpCatalog(tester, session);
      await tester.tap(find.text('Produk Satu'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Alergen: Susu'), 300);
      expect(find.textContaining('42', skipOffstage: false), findsNothing);
      expect(find.text('Kontribusi Anda', skipOffstage: false), findsNothing);
    });
  });

  group('T7 list state and dropdowns', () {
    testWidgets('editing another field keeps an unsupported stored grade', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sent = <Map<String, String>>[];
      CatalogApi.debugSender = (_, write) async {
        sent.add(write.fields);
        return (
          status: 200,
          data: {'id': 1, 'product_name': 'Nama baru', 'can_edit': true},
        );
      };
      final session = ListSession({
        'id': 1,
        'product_name': 'Produk Satu',
        'source': 'manual',
        'can_edit': true,
        'nutrition_grade': 'x-legacy',
        'environmental_grade': 'b',
      })..loggedIn = true;
      await pumpCatalog(tester, session);
      await tester.tap(find.text('Produk Satu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sunting produk'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('X-LEGACY (nilai tersimpan)'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama produk'),
        'Nama baru',
      );
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(sent.single['product_name'], 'Nama baru');
      expect(sent.single['nutrition_grade'], 'x-legacy');
      expect(sent.single['environmental_grade'], 'b');
    });

    test('uniqueChoices drops blanks and duplicates', () {
      expect(uniqueChoices(['Susu', ' Susu ', '', 'Teh']), ['Susu', 'Teh']);
    });

    testWidgets('returning from a detail keeps the list without reloading', (
      tester,
    ) async {
      final session = ListSession({'id': 1, 'product_name': 'Produk Satu'});
      await pumpCatalog(tester, session);
      expect(session.listCalls, 1);
      await tester.tap(find.text('Produk Satu'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(session.listCalls, 1);
      expect(find.text('Produk Dua', skipOffstage: false), findsOneWidget);
    });

    testWidgets('stale and duplicate filter values do not crash the sheet', (
      tester,
    ) async {
      final session = ListSession({});
      await pumpCatalog(tester, session);
      // Categories arrive duplicated; pick a brand, then let it go stale.
      await tester.tap(find.text('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semua').at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Merek Uji').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Terapkan'));
      await tester.pumpAndSettle();
      expect(find.text('Filter (1 aktif)'), findsOneWidget);
      session.brands = ['Merek lain'];
      await tester.tap(find.text('Filter (1 aktif)'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Filter produk'), findsOneWidget);
      expect(find.text('Merek Uji'), findsNothing);
    });
  });
}
