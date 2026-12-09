import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/main.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelf_detail_page.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Synthetic API replies in the backend's JSON shapes (test data only).
Map<String, dynamic> shelf(
  int id,
  String name, {
  int items = 3,
  int saves = 1,
}) => {
  'id': id,
  'name': name,
  'store_context': 'Minimarket uji',
  'description': 'Deskripsi $name',
  'owner': 'penguji',
  'item_count': items,
  'save_count': saves,
  'images': <String>[],
};

final featuredDetail = {
  ...shelf(7, 'Shelf unggulan'),
  'products': [
    {'id': 1, 'name': 'Produk A'},
    {'id': 2, 'name': 'Produk B'},
  ],
  'compared': [1, 2],
  'rows': [
    {
      'label': 'Protein',
      'kind': 'number',
      'unit': 'g',
      'cells': [
        {'value': 5, 'product_id': 1},
        {'value': 8, 'product_id': 2, 'best': true},
      ],
    },
  ],
};

final catalogPage = {
  'count': 1,
  'page': 1,
  'page_size': 12,
  'num_pages': 1,
  'results': [
    {'id': 3, 'product_name': 'Contoh Produk', 'brands': 'Merek Uji'},
  ],
};

/// Routes GETs by path; a null reply makes that endpoint fail.
class HomeSession extends CookieRequest {
  HomeSession({this.shelves, this.detail, this.products});
  final List<Map<String, dynamic>>? shelves;
  final Map<String, dynamic>? detail;
  final Map<String, dynamic>? products;
  final paths = <String>[];

  @override
  Future<dynamic> get(String url) async {
    final path = Uri.parse(url).path;
    paths.add(path);
    final reply = switch (path) {
      '/api/v1/shelves/' when shelves != null => {
        'count': shelves!.length,
        'page': 1,
        'num_pages': 1,
        'results': shelves,
      },
      '/api/v1/shelves/7/' => detail,
      '/api/v1/products/' => products,
      _ => null,
    };
    if (reply == null) throw const FormatException('offline');
    return reply;
  }
}

Future<void> pumpHome(WidgetTester tester, CookieRequest session) async {
  await tester.pumpWidget(
    Provider<CookieRequest>.value(
      value: session,
      child: const MaterialApp(home: BerandaPage()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// Scrolls the page itself; the comparison table has its own scrollables.
Future<void> scrollTo(WidgetTester tester, Finder finder) => tester
    .scrollUntilVisible(finder, 300, scrollable: find.byType(Scrollable).first);

void main() {
  testWidgets('shows the Figma hero, featured shelf table and shelf cards', (
    tester,
  ) async {
    final session = HomeSession(
      shelves: [
        shelf(7, 'Shelf unggulan'),
        shelf(8, 'Shelf satu produk', items: 1),
        shelf(9, 'Shelf baru', saves: 0),
      ],
      detail: featuredDetail,
    );
    await pumpHome(tester, session);

    expect(find.text('PilihYuk'), findsWidgets);
    expect(find.text('Bandingkan sebelum pilih.'), findsOneWidget);
    await scrollTo(tester, find.text('Shelf publik · 3 produk'));
    expect(find.byType(ComparisonTable, skipOffstage: false), findsOneWidget);
    // The highlight came from shelves; the catalog fallback is not fetched.
    expect(session.paths, isNot(contains('/api/v1/products/')));

    await scrollTo(tester, find.text('Shelf baru'));
    // Shelves with fewer than two products are not listed.
    expect(find.text('Shelf satu produk'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Bandingkan'), findsWidgets);
    await scrollTo(tester, find.text('Transparansi data'));
    await tester.scrollUntilVisible(
      find.text('PilihYuk bukan alat diagnosis atau nasihat medis.'),
      300,
    );
  });

  testWidgets('falls back to catalog samples when no shelf was saved', (
    tester,
  ) async {
    await pumpHome(
      tester,
      HomeSession(
        shelves: [shelf(9, 'Shelf baru', saves: 0)],
        products: catalogPage,
      ),
    );
    await scrollTo(tester, find.text('Contoh dari katalog'));
    expect(find.text('Contoh Produk', skipOffstage: false), findsOneWidget);
    expect(find.byType(ComparisonTable, skipOffstage: false), findsNothing);
  });

  testWidgets('shows retryable errors when the API is unreachable', (
    tester,
  ) async {
    await pumpHome(tester, HomeSession());
    await tester.scrollUntilVisible(
      find.text('Data produk gagal dimuat.'),
      300,
    );
    await tester.scrollUntilVisible(
      find.text('Shelf pilihan gagal dimuat.'),
      300,
    );
    expect(find.text('Coba lagi'), findsWidgets);
  });

  testWidgets('Cari Produk opens the catalog, Lihat semua shelf the shelves', (
    tester,
  ) async {
    final session = HomeSession(shelves: [], products: catalogPage);
    await pumpHome(tester, session);
    await tester.tap(find.widgetWithText(FilledButton, 'Cari Produk').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.widgetWithText(AppBar, 'Katalog Produk'), findsOneWidget);

    // The catalog shows the drawer button, so pop the route directly.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.scrollUntilVisible(
      find.widgetWithText(OutlinedButton, 'Lihat semua shelf'),
      300,
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Lihat semua shelf'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.widgetWithText(AppBar, 'Shelf'), findsOneWidget);
  });

  testWidgets('menu button opens the shared navigation drawer', (tester) async {
    await pumpHome(tester, HomeSession(shelves: [], products: catalogPage));
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.widgetWithText(ListTile, 'Katalog Produk'), findsOneWidget);
  });

  testWidgets('the app opens on Beranda', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PilihYukApp());
    await tester.pump();
    expect(find.byType(BerandaPage), findsOneWidget);
    // Let the offline requests and their timeouts finish.
    await tester.pump(const Duration(seconds: 31));
  });
}
