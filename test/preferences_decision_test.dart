import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pilihyuk_mobile/models/preferences.dart';
import 'package:pilihyuk_mobile/screens/preferences/decision_form_page.dart';
import 'package:pilihyuk_mobile/screens/preferences/decision_history_page.dart';
import 'package:pilihyuk_mobile/screens/preferences/preference_form_page.dart';
import 'package:pilihyuk_mobile/screens/preferences/preferences_api.dart';

class DecisionsApi extends PreferencesApi {
  DecisionsApi({this.showShelfFilters = false}) : super(CookieRequest());
  final bool showShelfFilters;
  static const csv = '\uFEFFid,product_name\n1,Produk Café\n';
  Map<String, String>? exported;
  Map<String, String> lastHistoryFilters = {};
  (int?, int?, String)? saved;

  @override
  Future<DecisionOptions> options({int? shelf, String query = ''}) async =>
      DecisionOptions.fromJson({
        'products': [
          if (query == 'susu') ...[
            {'id': 73, 'name': 'Aneka susu', 'brand': 'Merek A'},
            {'id': 74, 'name': 'Susu', 'brand': 'Merek B'},
          ] else if (shelf == 7 && query.isEmpty) ...[
            for (var index = 1; index <= DecisionOptions.productLimit; index++)
              {'id': index, 'name': 'Alternatif $index'},
          ] else if ((shelf == 7 && query == 'Produk A') ||
              (shelf == null && query.isEmpty))
            {'id': 42, 'name': 'Produk A', 'brand': 'Merek A'},
        ],
        'shelves': [
          {'id': 7, 'name': 'Shelf cocok'},
          {'id': 8, 'name': 'Shelf lain'},
        ],
      });

  @override
  Future<void> saveDecision({
    int? id,
    int? product,
    int? shelf,
    Set<int> compared = const {},
    required String note,
  }) async {
    saved = (product, shelf, note);
  }

  @override
  Future<String> export(Map<String, String> filters) async {
    exported = Map.of(filters);
    return csv;
  }

  @override
  Future<DecisionHistory> history(Map<String, String> filters, int page) async {
    lastHistoryFilters = Map.of(filters);
    return DecisionHistory.fromJson({
      'items': [
        {
          'id': 1,
          'product_id': 42,
          'product_name': 'Produk Cafe',
          'shelf_id': null,
          'shelf_name': 'Tidak diketahui',
          'note': '',
          'created_at': '2026-12-09T08:00:00Z',
        },
      ],
      'page': 1,
      'pages': 1,
      'summary': {'total': 1, 'shelves': 0, 'products': 1},
      'notices': [],
      'shelves': [
        if (showShelfFilters)
          for (final (index, name) in [
            'Belanja mingguan',
            'Minuman olahraga',
            'Produk keluarga',
            'Pilihan minimarket',
            'Cadangan rumah',
            'Area belanja terakhir',
          ].indexed)
            {'id': index + 7, 'name': name},
      ],
    });
  }
}

class PreviewApi extends PreferencesApi {
  PreviewApi() : super(CookieRequest());

  int attempts = 0;

  @override
  Future<List<PreferenceDraft>> preferences() async => const [
    PreferenceDraft(
      nutrient: 'protein',
      active: true,
      direction: 'max',
      weight: 2,
    ),
  ];

  @override
  Future<CombinedPreview> preview(List<PreferenceDraft> rows) async {
    if (++attempts == 1) {
      throw const PreferencesException('Pratinjau gagal sementara.');
    }
    return CombinedPreview.fromJson({
      'state': 'ready',
      'ranked_count': 1,
      'total_active': 1,
      'samples': [],
    });
  }
}

class RecordingPicker extends FilePickerPlatform {
  String? name;
  String? mime;
  Uint8List? content;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    name = fileName;
    mime = mimeType;
    content = bytes;
    return Uri.file('/tmp/$fileName');
  }
}

void main() {
  testWidgets('preview failures can be retried after scrolling to the panel', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = PreviewApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PreferenceFormPage(api: api)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(api.attempts, 1);
    expect(find.text('Pratinjau hasil'), findsNothing);

    final retry = find.text('Coba lagi');
    await tester.scrollUntilVisible(retry, 250);
    await tester.pumpAndSettle();
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    expect(find.text('Pratinjau gagal sementara.'), findsOneWidget);
    await tester.tap(retry);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('1 dari 1 produk dapat diurutkan.'), findsOneWidget);
  });

  testWidgets(
    'manual decision chooses product, validates the shelf, and saves without a note',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = DecisionsApi();
      await tester.pumpWidget(MaterialApp(home: DecisionFormPage(api: api)));
      await tester.pumpAndSettle();

      final dropdown = find.byType(DropdownButtonFormField<int>);
      expect(
        tester.getTopLeft(dropdown.first).dy,
        lessThan(tester.getTopLeft(dropdown.last).dy),
      );
      expect(
        tester.getTopLeft(dropdown.last).dy,
        lessThan(tester.getTopLeft(find.byType(TextFormField)).dy),
      );
      await tester.tap(dropdown.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Produk A · Merek A').last);
      await tester.pumpAndSettle();

      await tester.tap(dropdown.last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Shelf lain').last);
      await tester.pumpAndSettle();
      expect(
        find.text('Produk ini tidak ada di shelf yang dipilih.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Simpan keputusan'),
            )
            .onPressed,
        isNull,
      );

      await tester.tap(dropdown.last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Shelf cocok').last);
      await tester.pumpAndSettle();
      final submit = find.text('Simpan keputusan');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(api.saved, (42, 7, ''));
    },
  );

  testWidgets(
    'history uses the shelf title and sends filtered UTF-8 CSV to the file picker',
    (tester) async {
      final original = FilePickerPlatform.instance;
      final picker = RecordingPicker();
      FilePickerPlatform.instance = picker;
      addTearDown(() => FilePickerPlatform.instance = original);
      final api = DecisionsApi();
      await tester.pumpWidget(MaterialApp(home: DecisionHistoryPage(api: api)));
      await tester.pumpAndSettle();
      final title = find.text('Tidak diketahui');
      await tester.scrollUntilVisible(
        title,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);
      expect(find.text('Produk Cafe'), findsOneWidget);

      final search = find.byType(TextField);
      await tester.scrollUntilVisible(
        search,
        -180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(search, 'Café');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      final export = find.text('Ekspor CSV');
      await tester.scrollUntilVisible(
        export,
        -180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(export);
      await tester.pumpAndSettle();
      expect(api.exported, {'q': 'Café'});
      expect(picker.name, 'riwayat-keputusan.csv');
      expect(picker.mime, 'text/csv');
      expect(picker.content, utf8.encode(DecisionsApi.csv));
    },
  );

  testWidgets(
    'search selects the best match and clears a missing or empty query',
    (tester) async {
      final api = DecisionsApi();
      await tester.pumpWidget(MaterialApp(home: DecisionFormPage(api: api)));
      await tester.pumpAndSettle();
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('------'), findsOneWidget);
      expect(find.text('-------'), findsOneWidget);
      final search = find.byType(TextField).first;
      final dropdown = find.byType(DropdownButtonFormField<int>).first;

      Future<void> enter(String query) async {
        await tester.enterText(search, query);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
      }

      await enter('susu');
      expect(
        tester.widget<DropdownButtonFormField<int>>(dropdown).initialValue,
        74,
      );
      await enter('tidakada');
      expect(
        tester.widget<DropdownButtonFormField<int>>(dropdown).initialValue,
        isNull,
      );
      expect(find.text('------'), findsOneWidget);
      expect(
        find.text('Tidak ada produk yang cocok dengan pencarian.'),
        findsOneWidget,
      );
      await enter('susu');
      await enter('');
      expect(
        tester.widget<DropdownButtonFormField<int>>(dropdown).initialValue,
        isNull,
      );
    },
  );

  testWidgets('inline dates filter history and note edit still opens a page', (
    tester,
  ) async {
    final api = DecisionsApi();
    await tester.pumpWidget(MaterialApp(home: DecisionHistoryPage(api: api)));
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable).first;
    Future<void> tapVisible(Finder finder) async {
      await tester.scrollUntilVisible(finder, 160, scrollable: scrollable);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final dates = find.widgetWithText(OutlinedButton, 'Pilih tanggal');
    await tapVisible(dates.first);
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(api.lastHistoryFilters['dari'], isNull);

    final apply = find.text('Terapkan filter');
    await tapVisible(apply);
    expect(api.lastHistoryFilters['dari'], isNotNull);
    expect(api.lastHistoryFilters['sampai'], isNull);

    await tapVisible(dates);
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tapVisible(apply);
    expect(api.lastHistoryFilters['sampai'], api.lastHistoryFilters['dari']);
    expect(find.byType(DecisionHistoryPage), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);

    await tapVisible(find.text('Bersihkan filter'));
    expect(api.lastHistoryFilters, isEmpty);
    expect(dates, findsNWidgets(2));

    final note = find.text('Ubah catatan');
    await tester.scrollUntilVisible(
      note,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(note);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Ubah Catatan'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(DecisionHistoryPage), findsOneWidget);
    expect(find.byType(DecisionFormPage), findsNothing);
  });

  testWidgets('expanded filters survive scrolling off screen and back', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final bucket = PageStorageBucket();
    Widget page(Widget child) => MaterialApp(
      home: PageStorage(bucket: bucket, child: child),
    );
    const savedPanel = SizedBox(
      key: PageStorageKey('decision-history-filters'),
    );
    await tester.pumpWidget(page(savedPanel));
    bucket.writeState(tester.element(find.byWidget(savedPanel)), true);

    await tester.pumpWidget(page(DecisionHistoryPage(api: DecisionsApi())));
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable).first;
    final heading = find.text('Cari dan filter tanggal');
    await tester.scrollUntilVisible(heading, 160, scrollable: scrollable);
    await tester.pumpAndSettle();
    await tester.tap(heading);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await tester.ensureVisible(heading);
    await tester.pumpAndSettle();
    await tester.tap(heading);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);

    final tileContext = tester.element(find.byType(ExpansionTile));
    expect(PageStorage.of(tileContext).readState(tileContext), isTrue);

    final position = tester.state<ScrollableState>(scrollable).position;
    final previousOffset = position.pixels;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.byType(ExpansionTile), findsNothing);

    position.jumpTo(previousOffset);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'quick filters wrap and the shelf dropdown survives repeated changes',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = DecisionsApi(showShelfFilters: true);
      await tester.pumpWidget(MaterialApp(home: DecisionHistoryPage(api: api)));
      await tester.pumpAndSettle();
      Finder chip(String label) => find.widgetWithText(ChoiceChip, label);
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        chip('Area belanja terakhir'),
        140,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(chip('Area belanja terakhir')).dy,
        greaterThan(tester.getTopLeft(chip('Semua')).dy),
      );
      await tester.tap(chip('Area belanja terakhir'));
      await tester.pumpAndSettle();
      expect(api.lastHistoryFilters['shelf'], '12');

      final shelfDropdown = find.byType(DropdownButton<int>);
      await tester.scrollUntilVisible(
        shelfDropdown,
        140,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<DropdownButton<int>>(shelfDropdown).value, 12);
      await tester.tap(shelfDropdown);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(DropdownMenuItem<int>, 'Semua shelf').last,
      );
      await tester.pumpAndSettle();
      expect(api.lastHistoryFilters.containsKey('shelf'), isFalse);
      expect(tester.widget<DropdownButton<int>>(shelfDropdown).value, isNull);

      final heading = find.text('Cari dan filter tanggal');
      await tester.ensureVisible(heading);
      await tester.pumpAndSettle();
      await tester.tap(heading);
      await tester.pumpAndSettle();
      await tester.tap(heading);
      await tester.pumpAndSettle();
      expect(tester.widget<DropdownButton<int>>(shelfDropdown).value, isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
