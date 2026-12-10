import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/screens/account_page.dart';
import 'package:provider/provider.dart';

class _Req extends CookieRequest {
  _Req(this.staff);
  final bool staff;
  @override
  bool get loggedIn => true;
  @override
  Future<dynamic> get(String url) async =>
      {'status': true, 'display_name': 'Rani Ayu', 'username': 'rani@example.com', 'email': 'rani@example.com', 'is_staff': staff};
}

Future<void> _pump(WidgetTester tester, bool staff) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(Provider<CookieRequest>.value(value: _Req(staff), child: const MaterialApp(home: AccountPage())));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('account page shows the web profile sections', (tester) async {
    await _pump(tester, false);
    expect(find.text('Rani Ayu'), findsWidgets);
    for (final t in ['Data akun', 'Aktivitasmu', 'Preferensi Nutrisi', 'Riwayat Keputusan', 'Shelf Saya', 'Logout']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.text('Ganti password'), findsNWidgets(2));
    expect(find.text('Moderasi Data'), findsNothing);
  });

  testWidgets('staff also sees Moderasi Data', (tester) async {
    await _pump(tester, true);
    expect(find.text('Moderasi Data'), findsOneWidget);
  });
}
