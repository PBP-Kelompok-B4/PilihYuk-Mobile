import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/catalog_api.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart';

const masked =
    'Ab3dEf6hIj9lMn2pQr5tUv8xYz1bCd4fGh7jKl0nOp3rSt6vWx9zAb2dEf5hIj8l';

class Session extends CookieRequest {
  final posts = <Map<String, String>>[];
  @override
  Future<dynamic> get(String url) async {
    final path = Uri.parse(url).path;
    if (path.endsWith('csrf/')) return {'token': masked};
    if (path.endsWith('42/')) {
      return {
        'id': 42,
        'product_name': 'Susu',
        'can_edit': true,
        'can_delete': true,
      };
    }
    return {'count': 0, 'page': 1, 'page_size': 12, 'results': []};
  }

  // Native writes must not use CookieRequest.post: it cannot send Referer.
  @override
  Future<dynamic> post(String url, dynamic data) async =>
      fail('catalog write used CookieRequest.post');
}

void main() {
  late Session session;
  setUp(() {
    CatalogApi.debugSender = (request, write) async {
      expect(request, same(session));
      expect(write.headers['referer'], endsWith('/'));
      expect(write.headers['x-csrftoken'], masked);
      session.posts.add(write.fields);
      return (status: 201, data: {'id': 42, 'product_name': 'Susu'});
    };
  });
  tearDown(() => CatalogApi.debugSender = null);
  Future<void> open(WidgetTester t) async {
    session = Session()..loggedIn = true;
    await t.pumpWidget(
      Provider<CookieRequest>.value(
        value: session,
        child: const MaterialApp(home: ProductCatalogPage()),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('lookup preserves barcode, sends CSRF and opens owner actions', (
    t,
  ) async {
    await open(t);
    await t.tap(find.byTooltip('Tambah produk'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), '0123456789012');
    await t.tap(find.text('Cari produk'));
    await t.pumpAndSettle();
    expect(session.posts.single, {
      'barcode': '0123456789012',
      'csrfmiddlewaretoken': masked,
    });
    expect(find.text('Sunting produk'), findsOneWidget);
    await t.tap(find.text('Hapus produk'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Hapus produk'));
    await t.pumpAndSettle();
    expect(find.text('Hapus Susu?'), findsOneWidget);
    await t.tap(find.text('Batal'));
    await t.pumpAndSettle();
    expect(session.posts, hasLength(1));
  });
  testWidgets('authenticated history shows empty state', (t) async {
    await open(t);
    await t.tap(find.byTooltip('Riwayat lihat'));
    await t.pumpAndSettle();
    expect(find.text('Belum ada produk yang dilihat.'), findsOneWidget);
  });
  testWidgets('manual form requires a name and preserves zero sodium', (
    t,
  ) async {
    t.view.physicalSize = const Size(900, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await open(t);
    await t.tap(find.byTooltip('Tambah produk'));
    await t.pumpAndSettle();
    await t.tap(find.text('Tambah produk manual'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();
    expect(find.text('Nama produk wajib diisi.'), findsOneWidget);
    expect(session.posts, isEmpty);
    await t.enterText(find.widgetWithText(TextFormField, 'Nama produk'), 'Uji');
    await t.enterText(find.widgetWithText(TextFormField, 'Natrium (g)'), '0');
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();
    expect(session.posts.single['sodium_100g'], '0');
  });
}
