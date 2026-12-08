import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart';
import 'package:provider/provider.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';

class DrawerRequest extends CookieRequest {
  @override
  Future<dynamic> get(String url) async => {
    'count': 0,
    'page': 1,
    'page_size': 12,
    'results': [],
  };
}

void main() {
  testWidgets('drawer opens every module page', (tester) async {
    await tester.pumpWidget(
      Provider<CookieRequest>.value(
        value: DrawerRequest(),
        child: const MaterialApp(home: ProductCatalogPage()),
      ),
    );
    const titles = [
      'Katalog Produk',
      'Shelf',
      'Rekomendasi',
      'Antrean Data',
      'Preferensi',
    ];
    for (final title in titles) {
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, title));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, title), findsOneWidget);
    }
  });
}
