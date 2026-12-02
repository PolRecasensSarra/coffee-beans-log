import 'package:remembrew/data/remote/coffee_db_client.dart';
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

  test('coffeeDB lot maps to a specialty coffee', () {
    final r = CoffeeDbClient.parseLot({
      'name': 'Kieni AA',
      'roaster_name': 'Tim Wendelboe',
      'country_code': 'ke',
      'region': 'Nyeri',
      'subregion': 'Karatina',
      'altitude_masl': 1750,
      'variety_id': 'sl28',
      'process_id': 'washed',
      'harvest_year': 2025,
      'cupping_score': 88.5,
      'tasting_notes': ['blackcurrant', 'brown sugar'],
      'roast_level': 'light',
      'coffeedb_url': 'https://coffeedb.pro/coffees/1',
    });
    final c = r.coffee;
    expect(c.isSpecialty, isTrue);
    expect(c.scaScore, 88.5);
    expect(c.roastLevel, RoastLevel.light);
    expect(c.process, ProcessMethod.washed);
    expect(c.origins.single.countryCode, 'KE');
    expect(c.origins.single.region, 'Nyeri, Karatina');
    expect(c.altitudeLabel, '1750 masl');
    expect(c.varieties, 'SL28');
    expect(c.roasterNotes, ['Blackcurrant', 'Brown Sugar']);
    expect(c.sourceUrl, isNotNull);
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
