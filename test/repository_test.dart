import 'dart:convert';
import 'dart:typed_data';

import 'package:remembrew/data/backup_service.dart';
import 'package:remembrew/data/coffee_repository.dart';
import 'package:remembrew/data/db/app_database.dart';
import 'package:remembrew/domain/coffee_filter.dart';
import 'package:remembrew/domain/enums.dart';
import 'package:remembrew/domain/flavor_wheel.dart';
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

  test('one brew setting per drink, replaced on save', () async {
    final id = (await repo.search(const CoffeeFilter(query: 'kieni'))).first.coffee.id!;
    await repo.saveBrew(BrewSetting(coffeeId: id, drinkType: DrinkType.espresso, grindLevel: 3));
    await repo.saveBrew(BrewSetting(coffeeId: id, drinkType: DrinkType.espresso, grindLevel: 5));
    await repo.saveBrew(BrewSetting(
        coffeeId: id, drinkType: DrinkType.coffeeWithMilk, temperature: 3));
    final d = (await repo.getDetail(id))!;
    expect(d.brews.length, 2);
    expect(d.brews[DrinkType.espresso]!.grindLevel, 5);
    expect(d.brews[DrinkType.coffeeWithMilk]!.temperature, 3);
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

  test('backup round trip: merge skips duplicates, replace restores', () async {
    final id = (await repo.search(const CoffeeFilter(query: 'kieni'))).first.coffee.id!;
    await repo.saveBrew(BrewSetting(coffeeId: id, drinkType: DrinkType.long, grindLevel: 7));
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
    expect(detail.brews[DrinkType.long]!.grindLevel, 7);
    await other.close();
  });

  test('backup rejects foreign files', () async {
    final backup = BackupService(repo);
    expect(() => backup.restore(Uint8List.fromList(utf8.encode('{"a":1}')), replace: true),
        throwsFormatException);
  });
}
