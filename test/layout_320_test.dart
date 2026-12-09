import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/screens/forgot_password.dart';
import 'package:pilihyuk_mobile/screens/login.dart';
import 'package:pilihyuk_mobile/screens/register.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelf_detail_page.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelf_form_page.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelves_page.dart';
import 'package:provider/provider.dart';

import 'data_correction_fakes.dart';

const longName = 'Mie instan goreng rasa ayam bawang pedas level lima edisi terbatas';

Map<String, dynamic> shelf(int id) => {
      'id': id, 'name': longName, 'store_context': 'Alfamart Cabang Depok Margonda Raya',
      'description': 'Deskripsi yang cukup panjang untuk memaksa baris baru di kartu shelf', 'owner': 'Rani Kusumawardhani',
      'item_count': 12, 'save_count': 123, 'saved': false, 'own': false, 'images': ['', '', ''],
    };

Map<String, dynamic> product(int id) =>
    {'id': id, 'name': '$longName $id', 'brand': 'Merek Panjang Sekali', 'quantity': '1000 ml', 'image_url': ''};

Map<String, dynamic> detail() => {
      ...shelf(1), 'notes': 'Catatan', 'is_private': false, 'is_owner': true,
      'products': [for (var i = 1; i <= 4; i++) product(i)],
      'compared': [1, 2, 3, 4],
      'rows': [
        {'label': 'Nutri-Score', 'kind': 'nutri', 'unit': '', 'cells': [
          for (var i = 1; i <= 4; i++) {'value': 'b', 'best': i == 1, 'product_id': i}]},
        {'label': 'Natrium', 'kind': 'number', 'unit': 'mg', 'field': 'sodium_100g', 'cells': [
          for (var i = 1; i <= 4; i++) {'value': i == 2 ? null : 120.5, 'best': i == 1, 'product_id': i}]},
      ],
    };

Future<void> show(WidgetTester tester, Widget page, FakeRequest request) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(Provider<CookieRequest>.value(value: request, child: MaterialApp(home: page)));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('shelf list and Shelf Saya fit 320px', (tester) async {
    late FakeRequest request;
    request = FakeRequest(() => request.urls.last.contains('/mine/')
        ? {'own': {'results': [shelf(1)]}, 'saved': {'results': [shelf(2)]}}
        : {'results': [shelf(1), shelf(2)], 'page': 1, 'num_pages': 2, 'count': 2})
      ..loggedIn = true;
    await show(tester, const ShelvesPage(), request);
    expect(find.textContaining('Mie instan'), findsWidgets);
    await tester.tap(find.text('Shelf Saya'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('shelf detail with a four column table fits 320px', (tester) async {
    await show(tester, const ShelfDetailPage(shelfId: 1), FakeRequest(detail)..loggedIn = true);
    await tester.scrollUntilVisible(find.text('Natrium'), 300, scrollable: find.byType(Scrollable).first);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shelf form fits 320px', (tester) async {
    await show(tester, const ShelfFormPage(), FakeRequest(() => {})..loggedIn = true);
  });

  testWidgets('login, register and forgot password fit 320px', (tester) async {
    for (final page in [const LoginPage(), const RegisterPage(), const ForgotPasswordPage()]) {
      await show(tester, page, FakeRequest(() => {}));
    }
  });
}
