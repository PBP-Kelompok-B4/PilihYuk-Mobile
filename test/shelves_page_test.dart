import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelves_page.dart';
import 'package:provider/provider.dart';

import 'data_correction_fakes.dart';

Map<String, dynamic> shelf(int id) => {'id': id, 'name': 'Shelf $id', 'store_context': '', 'description': '',
      'owner': 'Rani', 'item_count': 2, 'save_count': 0, 'saved': false, 'own': id == 2};

void main() {
  testWidgets('public shelves load more pages and restart on a new sort', (tester) async {
    late FakeRequest request;
    request = FakeRequest(() {
      final page = request.urls.last.contains('page=2') ? 2 : 1;
      return {'results': [shelf(page)], 'page': page, 'num_pages': 2, 'count': 2};
    });
    await tester.pumpWidget(Provider<CookieRequest>.value(
      value: request,
      child: const MaterialApp(home: ShelvesPage()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Shelf 1'), findsOneWidget);
    expect(find.text('Simpan ke Shelf Saya'), findsOneWidget);
    expect(find.text('Bandingkan'), findsOneWidget);

    await tester.tap(find.text('Muat lebih banyak'));
    await tester.pumpAndSettle();
    expect([find.text('Shelf 2'), find.text('Muat lebih banyak')].map((f) => f.evaluate().length), [1, 0]);
    expect(find.text('Simpan ke Shelf Saya'), findsOneWidget); // shelf 2 is the viewer's own

    await tester.tap(find.text('Populer'));
    await tester.pumpAndSettle();
    expect(request.urls.last, contains('urutan=populer&page=1'));
    expect(find.text('Shelf 2'), findsNothing);

    await tester.ensureVisible(find.text('Dapur'));
    await tester.tap(find.text('Dapur'));
    await tester.pumpAndSettle();
    expect(request.urls.last, contains('konteks=Dapur&urutan=populer&page=1'));
  });

  testWidgets('Buat shelf opens the form and the list reloads after it closes', (tester) async {
    late FakeRequest request;
    request = FakeRequest(() => request.urls.last.contains('/mine/')
        ? {'own': {'results': []}, 'saved': {'results': []}}
        : {'results': [], 'page': 1, 'num_pages': 1, 'count': 0})
      ..loggedIn = true;
    await tester.pumpWidget(Provider<CookieRequest>.value(
      value: request,
      child: const MaterialApp(home: ShelvesPage()),
    ));
    await tester.tap(find.text('Shelf Saya'));
    await tester.pumpAndSettle();
    final before = request.urls.where((url) => url.contains('/mine/')).length;

    await tester.tap(find.text('Buat shelf'));
    await tester.pumpAndSettle();
    expect(find.text('Nama shelf'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(request.urls.where((url) => url.contains('/mine/')).length, before + 1);
  });
}
