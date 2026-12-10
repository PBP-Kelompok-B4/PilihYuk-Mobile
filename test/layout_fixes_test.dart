import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/screens/data_correction/correction_widgets.dart' show showConfirmSheet;
import 'package:pilihyuk_mobile/screens/login.dart';
import 'package:pilihyuk_mobile/screens/preferences/preferences_style.dart';
import 'package:pilihyuk_mobile/widgets/left_drawer.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('the confirm sheet fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showConfirmSheet(context,
              title: 'Hapus shelf?', message: 'Shelf "Teh kemasan" dan daftar produknya akan dihapus.', confirmLabel: 'Hapus Shelf'),
          child: const Text('buka'),
        ),
      ),
    ));
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus Shelf'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the preferences navbar keeps the logo at full size on a narrow phone', (tester) async {
    Future<double> logoWidth(double width) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const MaterialApp(home: Scaffold(appBar: PreferencesAppBar(), endDrawer: Drawer())));
      return tester.getRect(find.byType(PilihYukBrand)).width;
    }

    addTearDown(tester.view.reset);
    expect(await logoWidth(320), closeTo(await logoWidth(800), 0.5));
  });

  group('Login opened on top of another page', () {
    Future<void> openLogin(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(Provider<CookieRequest>.value(
        value: CookieRequest(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage())),
              child: const Text('halaman asal'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('halaman asal'));
      await tester.pumpAndSettle();
    }

    testWidgets('has a back arrow and the menu', (tester) async {
      await openLogin(tester);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsNothing);
    });

    testWidgets('"Kembali ke katalog" returns to the page below instead of stacking a new one', (tester) async {
      await openLogin(tester);
      await tester.tap(find.text('Kembali ke katalog'));
      await tester.pumpAndSettle();
      expect(find.text('halaman asal'), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
    });
  });
}
