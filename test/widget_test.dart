import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart';
import 'package:provider/provider.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';

class DrawerRequest extends CookieRequest {
  // An empty page in both the catalog and the shelves list format.
  @override
  Future<dynamic> get(String url) async => {
    'count': 0,
    'page': 1,
    'page_size': 12,
    'num_pages': 1,
    'results': [],
  };
}

void main() {
  testWidgets('drawer opens every module page', (tester) async {
    // A fake session keeps every module page off the network (see catalog tests).
    await tester.pumpWidget(
      Provider<CookieRequest>.value(
        value: DrawerRequest(),
        child: const MaterialApp(home: ProductCatalogPage()),
      ),
    );
    // Not pumpAndSettle: a loading spinner on a page that fetches data never settles.
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    const routes = [
      ('Katalog', 'Katalog Produk'),
      ('Shelf', 'Shelf'),
      ('Rekomendasi', 'Rekomendasi'),
      ('Lengkapi Data', 'Antrean Data'),
      ('Preferensi', 'Preferensi'),
      ('Riwayat', 'Riwayat Keputusan'),
    ];
    for (final (label, title) in routes) {
      await tester.tap(find.byTooltip('Open navigation menu'));
      await settle();
      await tester.tap(find.widgetWithText(ListTile, label));
      await settle();
      expect(find.widgetWithText(AppBar, title), findsOneWidget);
    }
    await tester.tap(find.byTooltip('Open navigation menu'));
    await settle();
    await tester.tap(find.byTooltip('Beranda'));
    await settle();
    expect(find.byType(BerandaPage), findsOneWidget);
    // The drawer test uses real API clients with simulated time. Let the
    // recommendations read timeout settle after navigating away.
    await tester.pump(const Duration(seconds: 21));
  });

  testWidgets(
    'drawer history opens the native product detail only for an available product',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        Provider<CookieRequest>.value(
          value: HistoryDrawerRequest(),
          child: const MaterialApp(home: ProductCatalogPage()),
        ),
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final history = find.widgetWithText(ListTile, 'Riwayat');
      await tester.ensureVisible(history);
      await tester.pumpAndSettle();
      await tester.tap(history);
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Keputusan'), findsOneWidget);
      expect(find.text('Preferensi Nutrisi'), findsNothing);

      final productButton = find.text('Lihat Produk');
      final scrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        productButton,
        200,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(productButton, findsOneWidget);
      await tester.tap(productButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
        tester.widget<ProductDetailPage>(find.byType(ProductDetailPage)).id,
        42,
      );
      await tester.pump(const Duration(seconds: 25));
    },
  );
}

class HistoryDrawerRequest extends DrawerRequest {
  HistoryDrawerRequest() {
    loggedIn = true;
    jsonData['display_name'] = 'Pengguna uji';
  }

  @override
  Future<void> init() async {}

  @override
  Future<dynamic> get(String url) async {
    if (!Uri.parse(url).path.endsWith('/decisions/history/')) {
      return super.get(url);
    }
    return {
      'items': [
        {
          'id': 1,
          'product_id': 42,
          'product_name': 'Produk aktif',
          'shelf_name': 'Tanpa shelf',
          'note': '',
          'created_at': '2026-12-09T08:00:00Z',
        },
        {
          'id': 2,
          'product_id': null,
          'product_name': 'Produk tidak tersedia',
          'shelf_name': 'Tanpa shelf',
          'note': '',
          'created_at': '2026-12-09T08:00:00Z',
        },
      ],
      'page': 1,
      'pages': 1,
      'summary': {'total': 2, 'shelves': 0, 'products': 1},
      'notices': [],
      'shelves': [],
    };
  }
}
