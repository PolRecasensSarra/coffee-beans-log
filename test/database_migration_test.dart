import 'package:flutter_test/flutter_test.dart';
import 'package:remembrew/data/coffee_repository.dart';
import 'package:remembrew/data/db/app_database.dart';
import 'package:remembrew/data/legacy_migration.dart';
import 'package:remembrew/domain/coffee_filter.dart';
import 'package:remembrew/domain/equipment.dart';
import 'package:remembrew/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers.dart';

/// Purchases table as it was before v4 (no finished_date).
Future<void> _createV3Purchases(Database db) async {
  await db.execute('DROP TABLE purchases');
  await db.execute('''CREATE TABLE purchases (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    coffee_id INTEGER NOT NULL REFERENCES coffees(id) ON DELETE CASCADE,
    date INTEGER NOT NULL, price REAL, currency TEXT NOT NULL DEFAULT 'EUR',
    weight_g INTEGER, shop TEXT, roast_date INTEGER, opened_date INTEGER, notes TEXT)''');
}

Future<CoffeeRepository> _upgrade(String path, {int legacyGrindMax = 13}) async {
  final repo = CoffeeRepository(
      await AppDatabase.open(databaseFactoryFfi, path, legacyGrindMax: legacyGrindMax));
  addTearDown(() async {
    if (repo.db.isOpen) await repo.close();
  });
  return repo;
}

void main() {
  setUpAll(sqfliteFfiInit);

  test('a new database is at the current version with foreign keys on', () async {
    final repo = await openTestRepo();
    expect(await repo.db.getVersion(), AppDatabase.schemaVersion);
    final fk = await repo.db.rawQuery('PRAGMA foreign_keys');
    expect(fk.first.values.first, 1);
  });

  test('v1 database upgrades: brew settings become Magnifica recipes', () async {
    final path = tempDbPath('v1');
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

    final upgraded = await _upgrade(path, legacyGrindMax: 9);
    expect(await upgraded.db.getVersion(), AppDatabase.schemaVersion);
    final equipment = await upgraded.listEquipment();
    expect(equipment.single.name, 'Magnifica Start');
    expect(equipment.single.param('grind')!.max, 9);
    expect(equipment.single.defaultsFor('Espresso')['volume'], 40);
    final r = (await upgraded.getDetail(1))!.recipes.single;
    expect(r.drink, 'Espresso');
    expect(r.values, {'temperature': 3, 'strength': 2, 'grind': 9});
    expect(r.rating, 4.5);
    final tables = await upgraded.db
        .rawQuery("SELECT name FROM sqlite_master WHERE name = 'brew_settings'");
    expect(tables, isEmpty);
  });

  test('v2 databases upgrade with standard defaults', () async {
    final path = tempDbPath('v2');
    final v2 = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, _) async {
            await AppDatabase.createCoreTables(db);
            await AppDatabase.createEquipmentTables(db);
            // v2 had no defaults column: rebuild the table without it.
            await db.execute('DROP TABLE recipes');
            await db.execute('DROP TABLE equipment');
            await db.execute('''CREATE TABLE equipment (
              id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, type TEXT NOT NULL,
              grinder TEXT, notes TEXT, params_json TEXT NOT NULL, drinks_json TEXT NOT NULL,
              position INTEGER NOT NULL DEFAULT 0)''');
            await db.execute('''CREATE TABLE recipes (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              coffee_id INTEGER NOT NULL REFERENCES coffees(id) ON DELETE CASCADE,
              equipment_id INTEGER NOT NULL REFERENCES equipment(id) ON DELETE CASCADE,
              drink TEXT NOT NULL, name TEXT, values_json TEXT NOT NULL, notes TEXT,
              rating REAL, is_favorite INTEGER NOT NULL DEFAULT 0,
              updated_at INTEGER NOT NULL)''');
            await _createV3Purchases(db);
            final row = magnificaStartPreset().toRow()..remove('defaults_json');
            await db.insert('equipment', row);
          },
        ));
    await v2.close();

    final repo = await _upgrade(path);
    final e = (await repo.listEquipment()).single;
    expect(e.defaultsFor('Long')['volume'], 90);
    // v2 → v4 also gets the finished_date column.
    final id = await repo.saveCoffee(Coffee(name: 'X'));
    await repo.savePurchase(Purchase(coffeeId: id, finishedDate: DateTime(2026)));
    expect((await repo.getDetail(id))!.purchases.single.isFinished, isTrue);
  });

  test('v3 databases upgrade: purchases can be finished, data is kept', () async {
    final path = tempDbPath('v3');
    final v3 = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: (db, _) async {
            await AppDatabase.createCoreTables(db);
            await AppDatabase.createEquipmentTables(db);
            await _createV3Purchases(db);
            await db.insert('coffees', {
              'id': 1, 'name': 'Kept', 'form': 'wholeBean', 'composition': 'singleOrigin',
              'created_at': 0, 'updated_at': 0,
            });
            await db.insert('purchases', {'coffee_id': 1, 'date': 0, 'price': 9.5});
          },
        ));
    await v3.close();

    final repo = await _upgrade(path);
    expect(await repo.db.getVersion(), AppDatabase.schemaVersion);
    final cols = await repo.db.rawQuery('PRAGMA table_info(purchases)');
    expect(cols.map((c) => c['name']), contains('finished_date'));

    final p = (await repo.getDetail(1))!.purchases.single;
    expect(p.price, 9.5);
    expect(p.isFinished, isFalse);
    await repo.savePurchase(p..finishedDate = DateTime(2026, 2));
    expect(await repo.search(const CoffeeFilter(shelf: ShelfView.onShelf)), isEmpty);
  });

  group('legacy brew settings', () {
    test('a v1 row becomes a recipe row', () {
      final row = legacyBrewToRecipeRow({
        'coffee_id': 7, 'drink_type': 'americano', 'temperature': 1, 'coffee_amount': 3,
        'grind_level': 6, 'volume_ml': 150, 'notes': 'n', 'rating': 4,
      }, 2)!;
      final r = Recipe.fromRow(row);
      expect(r.coffeeId, 7);
      expect(r.equipmentId, 2);
      expect(r.drink, 'Americano');
      expect(r.values, {'temperature': 1, 'strength': 3, 'grind': 6, 'volume': 150});
      expect(r.notes, 'n');
      expect(r.rating, 4);
    });

    test('coffee id can be remapped; missing values are left out', () {
      final r = Recipe.fromRow(legacyBrewToRecipeRow(
          {'coffee_id': 7, 'drink_type': 'long', 'grind_level': 6}, 2, coffeeId: 70)!);
      expect(r.coffeeId, 70);
      expect(r.drink, 'Long');
      expect(r.values, {'grind': 6});
    });

    test('unknown drinks become Espresso; rows without coffee are skipped', () {
      expect(Recipe.fromRow(legacyBrewToRecipeRow(
              {'coffee_id': 1, 'drink_type': 'cappuccino'}, 1)!).drink,
          'Espresso');
      expect(legacyBrewToRecipeRow({'drink_type': 'espresso'}, 1), isNull);
    });

    test('filling standard defaults leaves customised equipment alone', () async {
      final repo = await openTestRepo();
      final custom = magnificaStartPreset()..drinkDefaults = {'Espresso': {'volume': 30}};
      final bare = magnificaStartPreset()
        ..name = 'Bare'
        ..drinkDefaults = {};
      final customId = await repo.saveEquipment(custom);
      final bareId = await repo.saveEquipment(bare);
      await fillStandardDefaults(repo.db);
      expect((await repo.getEquipment(customId))!.drinkDefaults, {'Espresso': {'volume': 30}});
      expect((await repo.getEquipment(bareId))!.drinkDefaults, magnificaDefaults);
    });

    test('migrating without a brew_settings table does nothing', () async {
      final repo = await openTestRepo();
      await migrateBrewSettingsTable(repo.db);
      expect(await repo.listEquipment(), isEmpty);
    });
  });
}
