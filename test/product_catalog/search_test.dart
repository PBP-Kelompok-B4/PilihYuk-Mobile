import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/screens/product_catalog/product_catalog_page.dart';

class CatalogSession extends CookieRequest {
  final pending = <(Uri, Completer<dynamic>)>[];
  @override
  Future<dynamic> get(String url) {
    final uri = Uri.parse(url);
    if (uri.path.endsWith('filters/')) {
      return Future.value({
        'brand': ['Uji'],
        'origin': [],
        'category': [],
        'nutrition_grade': [],
      });
    }
    final completer = Completer<dynamic>();
    pending.add((uri, completer));
    return completer.future;
  }

  void finish(int index, int page, String name) => pending[index].$2.complete({
    'page': page,
    'page_size': 1,
    'count': 2,
    'results': [
      {'id': page, 'product_name': name},
    ],
  });
}

void main() {
  testWidgets(
    'late replies cannot replace a newer search and pagination keeps filters',
    (tester) async {
      final session = CatalogSession();
      await tester.pumpWidget(
        Provider<CookieRequest>.value(
          value: session,
          child: const MaterialApp(home: ProductCatalogPage()),
        ),
      );
      await tester.enterText(find.byType(TextField), 'susu');
      await tester.pump(const Duration(milliseconds: 401));
      session.finish(1, 1, 'Hasil baru');
      await tester.pumpAndSettle();
      session.finish(0, 1, 'Hasil lama');
      await tester.pumpAndSettle();
      expect(find.text('Hasil lama'), findsNothing);
      await tester.tap(find.text('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(SwitchListTile, 'Berlabel halal'));
      await tester.tap(find.text('Terapkan'));
      await tester.pumpAndSettle();
      expect(
        session.pending.last.$1.queryParameters,
        containsPair('halal', '1'),
      );
      expect(
        session.pending.last.$1.queryParameters,
        containsPair('q', 'susu'),
      );
      session.finish(2, 1, 'Halaman satu');
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -650));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Muat lebih banyak'));
      await tester.pump();
      expect(
        session.pending.last.$1.queryParameters,
        containsPair('page', '2'),
      );
      expect(
        session.pending.last.$1.queryParameters,
        containsPair('halal', '1'),
      );
      session.finish(3, 2, 'Halaman dua');
      await tester.pumpAndSettle();
      expect(find.text('Muat lebih banyak'), findsNothing);
    },
  );
}
