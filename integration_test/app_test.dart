// Runs the real app against a running Django server. See README "Tes end-to-end".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pilihyuk_mobile/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpUntil(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 800));
      return;
    }
  }
  final shown = find.byType(Text).evaluate().map((e) => (e.widget as Text).data).join(' | ');
  throw TestFailure('Not found after 20 s: $finder\nOn screen: $shown');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('guest logs in, opens a public shelf and creates a shelf', (tester) async {
    await (await SharedPreferences.getInstance()).clear();
    await app.main();

    await pumpUntil(tester, find.byTooltip('Open navigation menu'));
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Shelf'));
    await pumpUntil(tester, find.text('Teh kemasan e2e'));

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk'));
    await pumpUntil(tester, find.text('Email atau username'));
    await tester.enterText(find.byType(TextFormField).at(0), 'tamu@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'rahasia123');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await pumpUntil(tester, find.text('Shelf Saya'));

    await pumpUntil(tester, find.text('Teh kemasan e2e'));
    await tester.tap(find.text('Teh kemasan e2e'));
    await pumpUntil(tester, find.textContaining('Teh Manis A'));
    expect(find.textContaining('Teh Tawar B'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Shelf Saya'));
    await pumpUntil(tester, find.text('Shelf buatanku'));
    // shortcut: a synthetic tap on this FAB does not register in the web test runner (it does in
    // test/shelves_page_test.dart and on a device), so call its handler; switch to tester.tap when it does.
    tester.widget<FloatingActionButton>(find.byType(FloatingActionButton)).onPressed!();
    await pumpUntil(tester, find.text('Nama shelf'));
    final name = 'Shelf e2e ${DateTime.now().millisecondsSinceEpoch}';
    await tester.enterText(find.widgetWithText(TextField, 'Nama shelf'), name);
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await pumpUntil(tester, find.text(name));
  });
  testWidgets('logged in user edits the account on the Akun page', (tester) async {
    await (await SharedPreferences.getInstance()).clear();
    await app.main();
    await pumpUntil(tester, find.byTooltip('Open navigation menu'));
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk'));
    await pumpUntil(tester, find.text('Email atau username'));
    await tester.enterText(find.byType(TextFormField).at(0), 'tamu@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'rahasia123');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await pumpUntil(tester, find.text('Shelf Saya'));

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Akun'));
    await pumpUntil(tester, find.text('Data akun'));
    await tester.enterText(find.byType(TextFormField).at(0), 'Tamu E2E');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan perubahan'));
    await pumpUntil(tester, find.text('Data akun diperbarui.'));
    await tester.scrollUntilVisible(find.text('Aktivitasmu'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Preferensi Nutrisi'), findsOneWidget);
  });
}
