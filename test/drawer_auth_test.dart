import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/screens/login.dart';
import 'package:pilihyuk_mobile/screens/register.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';
import 'package:provider/provider.dart';

class _Signed extends CookieRequest {
  _Signed(this._in);
  final bool _in;
  @override
  bool get loggedIn => _in;
  @override
  Map<String, dynamic> get jsonData => {};
  @override
  Future<dynamic> get(String url) async => {
    'authenticated': true,
    'display_name': 'Rani Ayu',
    'is_staff': false,
  };
}

Widget _app(CookieRequest r, Widget body) => Provider<CookieRequest>.value(
  value: r,
  child: MaterialApp(
    home: Scaffold(appBar: AppBar(), drawer: const LeftDrawer(), body: body),
  ),
);

void main() {
  testWidgets('guest drawer offers Masuk and Daftar', (tester) async {
    await tester.pumpWidget(_app(_Signed(false), const SizedBox()));
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Daftar'), 140);
    await tester.pumpAndSettle();
    expect(find.text('Daftar'), findsOneWidget);
    expect(find.text('Logout'), findsNothing);
  });

  testWidgets(
    'signed in drawer shows initials and name, fetched when missing',
    (tester) async {
      await tester.pumpWidget(_app(_Signed(true), const SizedBox()));
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(find.text('RA · Rani Ayu'), findsOneWidget);
      expect(find.textContaining('@'), findsNothing);
      await tester.scrollUntilVisible(find.text('Logout'), 140);
      await tester.pumpAndSettle();
      expect(find.text('Logout'), findsOneWidget);
    },
  );

  testWidgets('login page validates empty fields and shows the brand panel', (
    tester,
  ) async {
    await tester.pumpWidget(
      Provider<CookieRequest>.value(
        value: _Signed(false),
        child: const MaterialApp(home: LoginPage()),
      ),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pump();
    expect(find.text('Wajib diisi.'), findsNWidgets(2));
    await tester.scrollUntilVisible(
      find.text('Bandingkan sebelum pilih.'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Bandingkan sebelum pilih.'), findsOneWidget);
  });
  testWidgets('register as the only page still reaches Login and has a drawer', (tester) async {
    await tester.pumpWidget(Provider<CookieRequest>.value(
        value: _Signed(false), child: const MaterialApp(home: RegisterPage())));
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Sudah punya akun?'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.widgetWithText(TextButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
  });
}
