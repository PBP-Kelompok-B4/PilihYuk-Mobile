import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilihyuk_mobile/models/shelves.dart';
import 'package:pilihyuk_mobile/screens/shelves/shelf_detail_page.dart';

void main() {
  test('Shelf.fromJson reads the shelf list API fields', () {
    final shelf = Shelf.fromJson({
      'id': 3,
      'name': 'Mie instan',
      'store_context': 'Alfamart',
      'description': '',
      'is_private': false,
      'owner': 'Rani',
      'item_count': 4,
      'save_count': 1,
      'updated_at': '2026-11-20T10:00:00Z',
    });
    expect([shelf.id, shelf.name, shelf.storeContext, shelf.owner, shelf.itemCount, shelf.saveCount],
        [3, 'Mie instan', 'Alfamart', 'Rani', 4, 1]);
  });

  test('ShelfDetail reads products, compared ids and comparison rows', () {
    final detail = ShelfDetail.fromJson({
      'id': 3, 'name': 'Mie', 'store_context': '', 'description': '', 'notes': 'Murah', 'is_private': true,
      'owner': 'Rani', 'item_count': 2, 'save_count': 0, 'saved': false, 'is_owner': true,
      'products': [
        {'id': 1, 'name': 'A', 'brand': 'X', 'quantity': '80 g', 'image_url': ''},
        {'id': 2, 'name': 'B', 'brand': '', 'quantity': '', 'image_url': ''},
      ],
      'compared': [2, 1],
      'rows': [
        {'label': 'Nutri-Score', 'kind': 'nutri', 'unit': '', 'cells': [
          {'value': 'b', 'best': true, 'product_id': 2}, {'value': null, 'best': false, 'product_id': 1}]},
        {'label': 'Protein', 'kind': 'number', 'unit': 'g', 'preferred': true, 'cells': [
          {'value': 9.0, 'best': true, 'product_id': 2}, {'value': 'unknown', 'best': false, 'product_id': 1}]},
      ],
    });
    expect([detail.isOwner, detail.shelf.notes, detail.shelf.isPrivate], [true, 'Murah', true]);
    expect(detail.comparedProducts.map((p) => p.name), ['B', 'A']);
    final [nutri, protein] = detail.rows;
    expect(nutri.cells.map(nutri.display), ['B', 'Tidak diketahui']);
    expect(protein.cells.map(protein.display), ['9.0 g', 'Tidak diketahui']);
    expect([protein.preferred, protein.cells.first.best], [true, true]);
  });

  test('correctionFields follows the web table rule', () {
    final row = ComparisonRow.fromJson({'label': 'Natrium', 'kind': 'number', 'unit': 'mg', 'field': 'sodium_100g',
      'cells': [
        {'value': null, 'best': false, 'product_id': 1},
        {'value': 'unknown', 'best': false, 'product_id': 2},
        {'value': 120.0, 'best': true, 'product_id': 3},
      ]});
    final grade = ComparisonRow.fromJson({'label': 'Nutri-Score', 'kind': 'nutri', 'field': null,
      'cells': [{'value': null, 'best': false, 'product_id': 1}]});
    expect(row.cells.map(row.correctionFields), [['sodium_100g'], <String>[], null]);
    expect(grade.correctionFields(grade.cells.single), null);
    expect(row.cells.first.productId, 1);
  });

  testWidgets('ComparisonTable offers Pilih ini and Bantu lengkapi', (tester) async {
    final detail = ShelfDetail.fromJson({
      'id': 3, 'name': 'Mie', 'store_context': '', 'description': '', 'owner': 'Rani', 'item_count': 2,
      'save_count': 0, 'products': [{'id': 1, 'name': 'A'}, {'id': 2, 'name': 'B'}], 'compared': [1, 2],
      'rows': [{'label': 'Natrium', 'kind': 'number', 'unit': 'mg', 'field': 'sodium_100g', 'cells': [
        {'value': null, 'best': false, 'product_id': 1}, {'value': 90.0, 'best': false, 'product_id': 2}]}],
    });
    final chosen = <String>[];
    final corrected = <String>[];
    Future<void> pump({required bool loggedIn}) => tester.pumpWidget(MaterialApp(home: Scaffold(
          body: ComparisonTable(
            detail: detail,
            onChoose: loggedIn ? (p) => chosen.add(p.name) : null,
            onCorrect: (cell, fields) => corrected.add('${cell.productId} $fields'),
          ),
        )));

    await pump(loggedIn: false);
    expect(find.text('Pilih ini'), findsNothing);
    await pump(loggedIn: true);
    await tester.tap(find.text('Pilih ini').last);
    await tester.tap(find.textContaining('Bantu lengkapi'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tidak diketahui'), findsWidgets);
    await tester.tap(find.text('Bantu lengkapi data'));
    await tester.pumpAndSettle();
    expect([chosen, corrected], [['B'], ['1 [sodium_100g]']]);
  });

  test('bestTag names the direction of a best number only', () {
    ComparisonRow row(String direction, Object value, {bool best = true}) => ComparisonRow.fromJson({
          'label': 'x', 'kind': 'number', 'direction': direction,
          'cells': [{'value': value, 'best': best, 'product_id': 1}]});
    final up = row('max', 9.0), down = row('min', 120.0), grade = row('min', 'a'), plain = row('max', 3.0, best: false);
    expect([up, down, grade, plain].map((r) => r.bestTag(r.cells.single)), ['Tertinggi', 'Terendah', null, null]);
  });

  test('display follows the web table for grades, NOVA and estimates', () {
    ComparisonRow row(String kind, List<Map<String, dynamic>> cells) =>
        ComparisonRow.fromJson({'label': 'x', 'kind': kind, 'cells': cells});
    final green = row('green', [
      {'value': 'a-plus', 'best': true, 'product_id': 1},
      {'value': 'unknown', 'best': false, 'product_id': 2, 'estimate': 'c'},
      {'value': 'unknown', 'best': false, 'product_id': 3, 'estimate': ''},
    ]);
    expect(green.cells.map(green.display), ['A+', 'C · Estimasi', 'Tidak diketahui']);
    final origin = row('text', [{'value': 'indonesia', 'best': false, 'product_id': 1}, {'value': 'not-applicable', 'best': false, 'product_id': 2}]);
    expect(origin.cells.map(origin.display), ['Indonesia', 'Tidak berlaku']);
    expect(green.cells.map(green.correctionFields), [null, null, <String>[]]);
    final nova = row('nova', [{'value': 4, 'best': false, 'product_id': 1}]);
    expect(nova.display(nova.cells.single), 'NOVA 4');
  });

  test('toCsv writes the compared columns with quoted values', () {
    final detail = ShelfDetail.fromJson({
      'id': 3, 'name': 'Mie', 'store_context': '', 'description': '', 'owner': 'Rani', 'item_count': 2,
      'save_count': 0, 'products': [{'id': 1, 'name': 'Mi "Pedas"'}, {'id': 2, 'name': 'B'}], 'compared': [1, 2],
      'rows': [{'label': 'Natrium', 'kind': 'number', 'unit': 'mg', 'cells': [
        {'value': 900, 'best': false, 'product_id': 1}, {'value': null, 'best': false, 'product_id': 2}]}],
    });
    expect(detail.toCsv(), '"Kriteria","Mi ""Pedas""","B"\n"Natrium","900 mg","Tidak diketahui"');
  });

  test('tanggal, needsData and withSaved', () {
    expect(tanggal(DateTime(2026, 12, 8)), '8 Desember 2026');
    expect(tanggal(null), '-');
    ComparisonRow row(Object? value) =>
        ComparisonRow.fromJson({'label': 'x', 'kind': 'number', 'cells': [{'value': value, 'product_id': 1}]});
    expect([needsData([row(3)]), needsData([row(null)]), needsData([row('unknown')])], [false, true, true]);
    final shelf = Shelf.fromJson({'id': 1, 'name': 'A', 'store_context': '', 'description': '', 'owner': 'R',
      'item_count': 0, 'save_count': 0, 'created_at': '2026-12-01T03:00:00Z', 'saved': null});
    expect([shelf.saved, shelf.withSaved(true).saved, shelf.createdAt?.year], [null, true, 2026]);
  });

  test('apiError reads flat DRF validation errors', () {
    expect(apiError({'product_id': ['Produk tidak ada di shelf ini.']}), 'Produk tidak ada di shelf ini.');
  });

  test('apiError joins DRF field errors', () {
    expect(apiError({'errors': {'name': ['Wajib.'], 'product': ['Sudah ada.']}}), 'Wajib. Sudah ada.');
    expect(apiError({'detail': 'Tidak ditemukan.'}), 'Tidak ditemukan.');
    expect(apiError('html'), 'Terjadi kesalahan. Coba lagi.');
  });
}
