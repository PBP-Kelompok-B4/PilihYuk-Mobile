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

    const titles = [
      ('Katalog Produk', 'Katalog Produk'),
      ('Shelf', 'Shelf'),
      ('Rekomendasi', 'Rekomendasi'),
      ('Lengkapi Data', 'Antrean Data'),
      ('Preferensi', 'Preferensi'),
    ];
    for (final (tile, title) in titles) {
      await tester.tap(find.byTooltip('Open navigation menu'));
      await settle();
      await tester.tap(find.widgetWithText(ListTile, tile));
      await settle();
      expect(find.widgetWithText(AppBar, title), findsOneWidget);
    }
    await tester.tap(find.byTooltip('Open navigation menu'));
    await settle();
    await tester.tap(find.widgetWithText(ListTile, 'Beranda'));
    await settle();
    expect(find.byType(BerandaPage), findsOneWidget);
    // The drawer test uses real API clients with simulated time. Let the
    // recommendations read timeout settle after navigating away.
    await tester.pump(const Duration(seconds: 21));
  });
}
