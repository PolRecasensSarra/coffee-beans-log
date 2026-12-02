import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:remembrew/data/backup_service.dart';
import 'package:remembrew/data/coffee_repository.dart';
import 'package:remembrew/data/db/app_database.dart';
import 'package:remembrew/domain/coffee_filter.dart';
import 'package:remembrew/domain/enums.dart';
import 'package:remembrew/domain/equipment.dart';
import 'package:remembrew/domain/flavor_wheel.dart';
import 'package:remembrew/domain/freshness.dart';
import 'package:remembrew/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<CoffeeRepository> _openRepo() async {
  sqfliteFfiInit();
  final db = await AppDatabase.open(databaseFactoryFfi, inMemoryDatabasePath);
  return CoffeeRepository(db);
}

Future<void> _seed(CoffeeRepository repo) async {
  await repo.saveCoffee(Coffee(
    name: 'Kieni AA',
    roaster: 'Nomad',
    isSpecialty: true,
    scaScore: 88.5,
    roastLevel: RoastLevel.light,
    process: ProcessMethod.washed,
    acidity: 5,
    body: 2,
    altitudeMin: 1700,
    altitudeMax: 1900,
    bestFor: {BrewTarget.filter},
    roasterNotes: ['Blackcurrant', 'Grapefruit'],
    origins: [Origin(countryCode: 'KE', region: 'Nyeri')],
    rating: 4.5,
  ));
  await repo.saveCoffee(Coffee(
    name: 'Santos Espresso',
    roaster: 'Supermarket',
    form: CoffeeForm.ground,
    roastLevel: RoastLevel.dark,
    process: ProcessMethod.natural,
    acidity: 1,
    body: 5,
    bestFor: {BrewTarget.espresso},
    flavorTags: ['Dark chocolate', 'Toasted'],
    origins: [Origin(countryCode: 'BR')],
    rating: 3,
  ));
  await repo.saveCoffee(Coffee(
    name: 'House Blend',
    roaster: 'Nomad',
    isSpecialty: true,
    scaScore: 84,
    roastLevel: RoastLevel.medium,
    composition: Composition.blend,
    acidity: 3,
    bestFor: {BrewTarget.omni},
    aromaTags: ['Caramel'],
    origins: [Origin(countryCode: 'CO'), Origin(countryCode: 'ET', region: 'Guji')],
    isDecaf: true,
  ));
}

List<String> _names(List<CoffeeListItem> items) =>
    items.map((e) => e.coffee.name).toList()..sort();

void main() {
  late CoffeeRepository repo;

  setUp(() async {
    repo = await _openRepo();
    await _seed(repo);
  });
  tearDown(() => repo.close());

  test('search by name, roaster, country name and region', () async {
    expect(_names(await repo.search(const CoffeeFilter(query: 'kieni'))), ['Kieni AA']);
    expect(_names(await repo.search(const CoffeeFilter(query: 'nomad'))),
        ['House Blend', 'Kieni AA']);
    expect(_names(await repo.search(const CoffeeFilter(query: 'Brazil'))), ['Santos Espresso']);
    expect(_names(await repo.search(const CoffeeFilter(query: 'guji'))), ['House Blend']);
    expect(_names(await repo.search(const CoffeeFilter(query: 'grapefruit'))), ['Kieni AA']);
  });

  test('combined filters: country + roast + acidity', () async {
    final r = await repo.search(const CoffeeFilter(
      countries: {'KE', 'CO'},
      roastLevels: {RoastLevel.light, RoastLevel.medium},
      acidity: NumRange<int>(4),
    ));
    expect(_names(r), ['Kieni AA']);
  });

  test('specialty, form, decaf, composition filters', () async {
    expect(_names(await repo.search(const CoffeeFilter(specialty: false))), ['Santos Espresso']);
    expect(_names(await repo.search(const CoffeeFilter(forms: {CoffeeForm.ground}))),
        ['Santos Espresso']);
    expect(_names(await repo.search(const CoffeeFilter(decaf: true))), ['House Blend']);
    expect(_names(await repo.search(const CoffeeFilter(composition: Composition.blend))),
        ['House Blend']);
  });

  test('best-for includes omni coffees', () async {
    expect(_names(await repo.search(const CoffeeFilter(bestFor: {BrewTarget.espresso}))),
        ['House Blend', 'Santos Espresso']);
  });

  test('scores, altitude and flavour family', () async {
    expect(_names(await repo.search(const CoffeeFilter(minSca: 85))), ['Kieni AA']);
    expect(_names(await repo.search(const CoffeeFilter(minAltitude: 1800))), ['Kieni AA']);
    expect(_names(await repo.search(const CoffeeFilter(minRating: 3))),
        ['Kieni AA', 'Santos Espresso']);
    expect(
        _names(await repo.search(
            const CoffeeFilter(flavorCategories: {FlavorCategory.nuttyCocoa}))),
        ['Santos Espresso']);
    expect(
        _names(await repo.search(const CoffeeFilter(flavorCategories: {FlavorCategory.sweet}))),
        ['House Blend']);
  });

  test('sorting by SCA puts unscored coffees last', () async {
    final r = await repo.search(const CoffeeFilter(sort: SortOption.scaScore));
    expect(r.map((e) => e.coffee.name).toList(), ['Kieni AA', 'House Blend', 'Santos Espresso']);
  });

  test('sort direction can be reversed, unscored coffees stay last', () async {
    final az = await repo.search(const CoffeeFilter(sort: SortOption.name));
    final za = await repo.search(
        const CoffeeFilter(sort: SortOption.name, sortReversed: true));
    expect(az.map((e) => e.coffee.name).toList(),
        ['House Blend', 'Kieni AA', 'Santos Espresso']);
    expect(za.map((e) => e.coffee.name).toList(),
        ['Santos Espresso', 'Kieni AA', 'House Blend']);
    final lowestSca = await repo.search(
        const CoffeeFilter(sort: SortOption.scaScore, sortReversed: true));
    expect(lowestSca.map((e) => e.coffee.name).toList(),
        ['House Blend', 'Kieni AA', 'Santos Espresso']);
  });

  test('recipes per equipment: several per drink, favourite shows in list', () async {
    final id = (await repo.search(const CoffeeFilter(query: 'kieni'))).first.coffee.id!;
    final v60 = await repo.saveEquipment(Equipment.fromTemplate(EquipmentType.pourOver, name: 'V60'));
    final magnifica = await repo.saveEquipment(magnificaStartPreset());
    await repo.saveRecipe(Recipe(coffeeId: id, equipmentId: magnifica, drink: 'Espresso',
        values: {'grind': 4, 'temperature': 3}));
    await repo.saveRecipe(Recipe(coffeeId: id, equipmentId: magnifica, drink: 'Espresso',
        name: 'Short', values: {'grind': 3}));
    await repo.saveRecipe(Recipe(coffeeId: id, equipmentId: v60, drink: 'Filter',
        values: {'dose': 15.5, 'water': 250}, isFavorite: true));

    final d = (await repo.getDetail(id))!;
    expect(d.recipes.length, 3);
    expect(d.recipes.first.isFavorite, isTrue);
    expect(d.recipes.first.values['dose'], 15.5);
    expect(d.equipment[v60]!.param('dose')!.format(15.5), '15.5 g');

    final item = (await repo.search(const CoffeeFilter(query: 'kieni'))).first;
    expect(item.favoriteRecipe, 'V60 · Filter');

    // "Brewed with" filter.
    expect(_names(await repo.search(CoffeeFilter(equipmentIds: {v60}))), ['Kieni AA']);

    // Deleting equipment removes its recipes only.
    expect(await repo.recipeCountFor(magnifica), 2);
    await repo.deleteEquipment(magnifica);
    expect((await repo.getDetail(id))!.recipes.single.drink, 'Filter');
  });

  test('equipment params survive a save/load round trip', () async {
    final e = Equipment.fromTemplate(EquipmentType.espressoMachine, name: 'Gaggia')
      ..grinder = 'Niche Zero'
      ..params.add(EquipmentParam(
          key: newParamKey(), label: 'Milk', kind: ParamKind.choice, options: ['Whole', 'Oat']));
    final id = await repo.saveEquipment(e);
    final loaded = (await repo.getEquipment(id))!;
    expect(loaded.grinder, 'Niche Zero');
    expect(loaded.params.map((p) => p.label), contains('Milk'));
    expect(loaded.params.last.options, ['Whole', 'Oat']);
    expect(loaded.drinks, ['Espresso', 'Ristretto', 'Lungo']);
  });

  test('deleting a coffee cascades to purchases and origins', () async {
    final id = (await repo.search(const CoffeeFilter(query: 'kieni'))).first.coffee.id!;
    await repo.savePurchase(Purchase(coffeeId: id, price: 14.5, weightG: 250));
    await repo.deleteCoffee(id);
    expect(await repo.getDetail(id), isNull);
    expect((await repo.stats()).purchaseCount, 0);
    expect(await repo.usedCountryCodes(), isNot(contains('KE')));
  });

  test('stats aggregate purchases and origins', () async {
    final id = (await repo.search(const CoffeeFilter(query: 'kieni'))).first.coffee.id!;
    await repo.savePurchase(Purchase(coffeeId: id, price: 14.5, weightG: 250));
    await repo.savePurchase(Purchase(coffeeId: id, price: 15.5, weightG: 250));
    final s = await repo.stats();
    expect(s.coffeeCount, 3);
    expect(s.specialtyCount, 2);
    expect(s.totalSpent, 30);
    expect(s.totalKg, 0.5);
    expect(s.byCountry.keys, containsAll(['KE', 'BR', 'CO', 'ET']));
    expect(s.topRated.first.name, 'Kieni AA');
  });

  test('finished bags leave "On my shelf"; a new bag brings the coffee back', () async {
    final id = (await repo.search(const CoffeeFilter(query: 'kieni'))).first.coffee.id!;
    final bag = Purchase(coffeeId: id, date: DateTime(2026, 10, 1), roastDate: DateTime(2026, 9, 28));
    await repo.savePurchase(bag);
    const shelf = CoffeeFilter(shelf: ShelfView.onShelf);
    expect(_names(await repo.search(shelf)), contains('Kieni AA'));

    await repo.savePurchase(bag..finishedDate = DateTime(2026, 10, 20));
    expect(_names(await repo.search(shelf)), isNot(contains('Kieni AA')));
    expect(_names(await repo.search(const CoffeeFilter())), contains('Kieni AA'));
    // Coffees with no purchase logged count as on the shelf.
    expect(_names(await repo.search(shelf)), contains('House Blend'));

    final item = (await repo.search(const CoffeeFilter(query: 'kieni'))).single;
    expect(item.lastFinishedDate, DateTime(2026, 10, 20));
    expect(Freshness.of(item.coffee,
        roastDate: item.lastRoastDate, finishedDate: item.lastFinishedDate), isNull);

    await repo.savePurchase(Purchase(coffeeId: id, date: DateTime(2026, 11, 1)));
    expect(_names(await repo.search(shelf)), contains('Kieni AA'));
  });

  test('spent only adds purchases in the selected currency', () async {
    final id = (await repo.search(const CoffeeFilter(query: 'kieni'))).first.coffee.id!;
    await repo.savePurchase(Purchase(coffeeId: id, price: 10, currency: 'EUR'));
    await repo.savePurchase(Purchase(coffeeId: id, price: 12, currency: 'USD'));
    expect((await repo.stats(currency: 'EUR')).totalSpent, 10);
    expect((await repo.stats(currency: 'USD')).totalSpent, 12);
    expect((await repo.stats(currency: 'GBP')).totalSpent, 0);
    expect((await repo.stats(currency: 'EUR')).purchaseCount, 2);
  });

  test('removing or retyping a setting clears its values on save', () async {
    final id = (await repo.search(const CoffeeFilter(query: 'kieni'))).first.coffee.id!;
    final eqId = await repo.saveEquipment(magnificaStartPreset());
    await repo.saveRecipe(Recipe(coffeeId: id, equipmentId: eqId, drink: 'Espresso',
        values: {'grind': 4, 'volume': 40, 'temperature': 3}));
    expect(await repo.recipesUsingParam(eqId, 'volume'), 1);
    expect(await repo.recipesUsingParam(eqId, 'dose'), 0);

    final e = (await repo.getEquipment(eqId))!;
    e.params.removeWhere((p) => p.key == 'volume');
    await repo.saveEquipment(e);
    final values = (await repo.getDetail(id))!.recipes.single.values;
    expect(values, {'grind': 4, 'temperature': 3});
  });

  test('grind values keep one decimal and format without trailing zeros', () {
    final p = magnificaStartPreset().param('grind')!..step = 0.5;
    expect(p.format(2.5), '2.5');
    expect(p.format(3), '3');
    expect(p.format(3.0), '3');
  });

  test('merge import only stores photos of coffees it inserts', () async {
    final asked = <Object?>[];
    final n = await repo.restoreTables({
      'coffees': [
        // duplicate of an existing coffee: skipped, no photo written
        {'id': 1, 'name': 'Kieni AA', 'roaster': 'Nomad', 'form': 'wholeBean',
         'composition': 'singleOrigin', 'created_at': 0, 'updated_at': 0,
         'photo_base64': 'AAAA'},
        {'id': 2, 'name': 'New One', 'roaster': 'Z', 'form': 'wholeBean',
         'composition': 'singleOrigin', 'created_at': 0, 'updated_at': 0,
         'photo_base64': 'BBBB'},
      ],
    }, replace: false, photoFor: (row) async {
      asked.add(row['name']);
      return '/fake/${row['name']}.jpg';
    });
    expect(n, 1);
    expect(asked, ['New One']);
    final c = (await repo.search(const CoffeeFilter(query: 'new one'))).single.coffee;
    expect(c.photoPath, '/fake/New One.jpg');
  });

  test('backup round trip: merge skips duplicates, replace restores', () async {
    final id = (await repo.search(const CoffeeFilter(query: 'kieni'))).first.coffee.id!;
    final eq = await repo.saveEquipment(magnificaStartPreset());
    await repo.saveRecipe(Recipe(coffeeId: id, equipmentId: eq, drink: 'Long', values: {'grind': 7}));
    final backup = BackupService(repo);
    final json = await backup.buildBackup(includePhotos: false);
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(json)));

    expect(await backup.restore(bytes, replace: false), 0);

    final other = await _openRepo();
    final imported = await BackupService(other).restore(bytes, replace: true);
    expect(imported, 3);
    final restored = (await other.search(const CoffeeFilter(query: 'kieni'))).first.coffee;
    expect(restored.origins.single.region, 'Nyeri');
    expect(restored.roasterNotes, ['Blackcurrant', 'Grapefruit']);
    final detail = (await other.getDetail(restored.id!))!;
    expect(detail.recipes.single.drink, 'Long');
    expect(detail.recipes.single.values['grind'], 7);
    expect(detail.equipment[detail.recipes.single.equipmentId]!.name, 'Magnifica Start');
    await other.close();
  });

  test('backup rejects foreign files', () async {
    final backup = BackupService(repo);
    expect(() => backup.restore(Uint8List.fromList(utf8.encode('{"a":1}')), replace: true),
        throwsFormatException);
  });

  test('version 1 backups (Magnifica settings) import as recipes', () async {
    final legacy = {
      'format': 'coffee-beans-log-backup',
      'version': 1,
      'coffees': [
        {
          'id': 7, 'name': 'Old Bag', 'roaster': 'X', 'form': 'wholeBean',
          'composition': 'singleOrigin', 'is_favorite': 0, 'is_specialty': 0,
          'is_decaf': 0, 'created_at': 0, 'updated_at': 0,
        },
      ],
      'brew_settings': [
        {'coffee_id': 7, 'drink_type': 'coffeeWithMilk', 'temperature': 2,
         'coffee_amount': 3, 'grind_level': 5, 'volume_ml': 120, 'notes': 'Double'},
      ],
    };
    final n = await BackupService(repo)
        .restore(Uint8List.fromList(utf8.encode(jsonEncode(legacy))), replace: false);
    expect(n, 1);
    final c = (await repo.search(const CoffeeFilter(query: 'old bag'))).single.coffee;
    final r = (await repo.getDetail(c.id!))!.recipes.single;
    expect(r.drink, 'Coffee with milk');
    expect(r.values, {'temperature': 2, 'strength': 3, 'grind': 5, 'volume': 120});
    expect(r.notes, 'Double');
  });

  test('v1 database upgrades: brew settings become Magnifica recipes', () async {
    sqfliteFfiInit();
    final path = '${Directory.systemTemp.path}/remembrew_v1_test_${DateTime.now().microsecondsSinceEpoch}.db';
    final v1 = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await AppDatabase.createCoreTables(db);
            await db.execute('''CREATE TABLE brew_settings (
              id INTEGER PRIMARY KEY AUTOINCREMENT, coffee_id INTEGER NOT NULL,
              drink_type TEXT NOT NULL, temperature INTEGER NOT NULL,
              coffee_amount INTEGER NOT NULL, grind_level INTEGER NOT NULL,
              volume_ml INTEGER, notes TEXT, rating REAL, UNIQUE(coffee_id, drink_type))''');
            await db.insert('coffees', {
              'id': 1, 'name': 'Legacy', 'form': 'wholeBean', 'composition': 'singleOrigin',
              'created_at': 0, 'updated_at': 0,
            });
            await db.insert('brew_settings', {
              'coffee_id': 1, 'drink_type': 'espresso', 'temperature': 3,
              'coffee_amount': 2, 'grind_level': 9, 'rating': 4.5,
            });
          },
        ));
    await v1.close();

    final db = await AppDatabase.open(databaseFactoryFfi, path, legacyGrindMax: 9);
    final upgraded = CoffeeRepository(db);
    final equipment = await upgraded.listEquipment();
    expect(equipment.single.name, 'Magnifica Start');
    expect(equipment.single.param('grind')!.max, 9);
    final r = (await upgraded.getDetail(1))!.recipes.single;
    expect(r.drink, 'Espresso');
    expect(r.values['grind'], 9);
    expect(r.rating, 4.5);
    final tables = await db.rawQuery("SELECT name FROM sqlite_master WHERE name = 'brew_settings'");
    expect(tables, isEmpty);
    await upgraded.close();
    File(path).deleteSync();
  });
}
