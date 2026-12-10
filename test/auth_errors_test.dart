import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/screens/account_page.dart';
import 'package:pilihyuk_mobile/screens/forgot_password.dart';
import 'package:pilihyuk_mobile/screens/login.dart';
import 'package:pilihyuk_mobile/screens/register.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Req extends CookieRequest {
  _Req({this.postReply = const {}, this.getReply = const {}, this.logoutGate});
  final Map<String, dynamic> postReply, getReply;
  final Completer<dynamic>? logoutGate;
  int logoutCalls = 0;
  @override
  Future<dynamic> logout(String url) {
    logoutCalls++;
    return logoutGate!.future;
  }
  @override
  Future<dynamic> post(String url, dynamic data) async => postReply;
  @override
  Future<dynamic> get(String url) async => getReply;
}

Future<void> _pump(WidgetTester tester, CookieRequest request, Widget home) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(Provider<CookieRequest>.value(value: request, child: MaterialApp(home: home)));
  await tester.pump();
}

void main() {
  testWidgets('register shows the server message when the sign-up limit is hit', (tester) async {
    await _pump(tester, _Req(postReply: {'status': false, 'message': 'Terlalu sering mendaftar.'}), const RegisterPage());
    final fields = find.byType(TextFormField);
    for (var i = 0; i < 4; i++) {
      await tester.enterText(fields.at(i), i == 1 ? 'rani@email.com' : 'Rahasia123');
    }
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Terlalu sering mendaftar.'), findsOneWidget);
  });

  testWidgets('forgot password shows the server message when the mail limit is hit', (tester) async {
    await _pump(tester, _Req(postReply: {'status': false, 'message': 'Terlalu sering meminta tautan.'}),
        const ForgotPasswordPage());
    await tester.enterText(find.byType(TextFormField).first, 'rani@email.com');
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Terlalu sering meminta tautan.'), findsOneWidget);
    expect(find.text('Email tidak valid.'), findsNothing);
  });

  testWidgets('login to register and back keeps one auth page in the stack', (tester) async {
    await _pump(tester, _Req(), const LoginPage());
    await tester.tap(find.text('Daftar sekarang'));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterPage), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Masuk'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(tester.state<NavigatorState>(find.byType(Navigator)).canPop(), isFalse);
  });

  testWidgets('an expired session on the account page sends the user to login', (tester) async {
    await _pump(tester, _Req(getReply: {'detail': 'Authentication credentials were not provided.'}), const AccountPage());
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('Sesi berakhir. Silakan masuk lagi.'), findsOneWidget);
  });

  testWidgets('a reply that is not a profile shows the retry view and keeps the session', (tester) async {
    await _pump(tester, _Req(getReply: {'status': true}), const AccountPage());
    await tester.pumpAndSettle();
    expect(find.text('Data akun gagal dimuat.'), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);
  });

  testWidgets('tapping Logout twice sends one logout request', (tester) async {
    final gate = Completer<dynamic>();
    final request = _Req(getReply: {'username': 'rani@email.com', 'display_name': 'Rani'}, logoutGate: gate);
    await _pump(tester, request, const AccountPage());
    await tester.pumpAndSettle();
    final logout = find.widgetWithText(OutlinedButton, 'Logout');
    await tester.ensureVisible(logout);
    await tester.tap(logout);
    await tester.pump();
    await tester.tap(logout, warnIfMissed: false);
    await tester.pump();
    expect(request.logoutCalls, 1);
    gate.completeError(Exception('offline'));
    await tester.pumpAndSettle();
  });
}
