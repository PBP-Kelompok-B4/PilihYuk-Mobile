import 'package:flutter_test/flutter_test.dart';
import 'package:pilihyuk_mobile/models/shelves.dart';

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
          {'value': 'b', 'best': true}, {'value': null, 'best': false}]},
        {'label': 'Protein', 'kind': 'number', 'unit': 'g', 'preferred': true, 'cells': [
          {'value': 9.0, 'best': true}, {'value': 'unknown', 'best': false}]},
      ],
    });
    expect([detail.isOwner, detail.shelf.notes, detail.shelf.isPrivate], [true, 'Murah', true]);
    expect(detail.comparedProducts.map((p) => p.name), ['B', 'A']);
    final [nutri, protein] = detail.rows;
    expect(nutri.cells.map(nutri.display), ['B', 'Tidak diketahui']);
    expect(protein.cells.map(protein.display), ['9.0 g', 'unknown']);
    expect([protein.preferred, protein.cells.first.best], [true, true]);
  });

  test('apiError joins DRF field errors', () {
    expect(apiError({'errors': {'name': ['Wajib.'], 'product': ['Sudah ada.']}}), 'Wajib. Sudah ada.');
    expect(apiError({'detail': 'Tidak ditemukan.'}), 'Tidak ditemukan.');
    expect(apiError('html'), 'Terjadi kesalahan. Coba lagi.');
  });
}
