import 'package:remembrew/data/remote/open_food_facts_client.dart';
import 'package:remembrew/domain/enums.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Open Food Facts product maps to a prefilled coffee', () {
    final r = OpenFoodFactsClient.parseProduct({
      'product_name': 'Café en grano Colombia Supremo',
      'brands': 'Marcilla, JDE',
      'image_front_url': 'https://images.openfoodfacts.org/x.jpg',
      'product_quantity': '500',
      'categories_tags': ['en:beverages', 'en:coffees', 'en:coffee-beans'],
      'labels_tags': ['en:100-arabica'],
      'origins': 'Colombia',
    }, barcode: '8410091000000');

    expect(r.coffee.name, 'Café en grano Colombia Supremo');
    expect(r.coffee.roaster, 'Marcilla');
    expect(r.coffee.barcode, '8410091000000');
    expect(r.coffee.form, CoffeeForm.wholeBean);
    expect(r.coffee.species, Species.arabica);
    expect(r.coffee.origins.single.countryCode, 'CO');
    expect(r.weightG, 500);
    expect(r.imageUrl, isNotNull);
  });

  test('Open Food Facts detects ground decaf', () {
    final r = OpenFoodFactsClient.parseProduct({
      'product_name': 'Descafeinado molido',
      'categories_tags': ['en:ground-coffees', 'en:decaffeinated-coffees'],
    });
    expect(r.coffee.form, CoffeeForm.ground);
    expect(r.coffee.isDecaf, isTrue);
  });

  test('Open Food Facts search hit (list fields, lang prefixes) is parsed', () {
    final r = OpenFoodFactsClient.parseProduct({
      'code': '8000070035188',
      'product_name': 'Qualità Oro',
      'brands': ['xx:Lavazza'],
      'categories': ['en:beverages', 'en:coffees', 'en:ground-coffees'],
      'labels': ['en:100-arabica'],
      'origins': ['en:brazil', 'en:colombia'],
      'product_quantity': 250.0,
    }, barcode: '8000070035188');
    expect(r.coffee.roaster, 'Lavazza');
    expect(r.coffee.name, 'Qualità Oro');
    expect(r.coffee.form, CoffeeForm.ground);
    expect(r.coffee.species, Species.arabica);
    expect(r.coffee.origins.map((o) => o.countryCode), ['BR', 'CO']);
    expect(r.coffee.composition, Composition.blend);
    expect(r.weightG, 250);
  });
}
