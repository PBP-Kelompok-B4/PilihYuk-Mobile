import 'package:flutter_test/flutter_test.dart';
import 'package:pilihyuk_mobile/models/product_catalog.dart';

void main() {
  test('retains leading zero barcode and zero nutrients', () {
    final product = CatalogProduct.fromJson({
      'id': 1,
      'product_name': 'Susu',
      'code': '0123456789012',
      'sodium_100g': 0,
      'energy_kcal_100g': 0.5,
      'environmental_grade_estimated': 'estimated',
      'environmental_is_estimated': true,
    });
    expect(product.value('code'), '0123456789012');
    expect(product.nutrient('sodium_100g'), 0);
    expect(product.energy, 0.5);
    expect(product.environmentalEstimated, isTrue);
    expect(product.nutrient('fat_100g'), isNull);
  });

  test('rejects invalid list and product structures', () {
    expect(() => CatalogPage.fromJson({'results': []}), throwsFormatException);
    expect(() => CatalogProduct.fromJson({'id': '1'}), throwsFormatException);
  });
}
