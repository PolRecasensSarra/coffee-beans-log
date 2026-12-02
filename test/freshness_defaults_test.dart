import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:remembrew/data/coffee_repository.dart';
import 'package:remembrew/data/db/app_database.dart';
import 'package:remembrew/domain/enums.dart';
import 'package:remembrew/domain/equipment.dart';
import 'package:remembrew/domain/freshness.dart';
import 'package:remembrew/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('freshness', () {
    final roast = DateTime(2026, 11, 1);
    Freshness f(Coffee c, int day, {DateTime? opened}) =>
        Freshness.of(c, roastDate: roast, openedDate: opened, now: roast.add(Duration(days: day)))!;

    test('espresso beans rest 10 days, then 6 weeks at their best', () {
      final c = Coffee(name: 'E', bestFor: {BrewTarget.espresso});
      expect(f(c, 3).stage, FreshnessStage.resting);
      expect(f(c, 3).summary, 'Resting · ready in 7 days');
      expect(f(c, 12).stage, FreshnessStage.peak);
      expect(f(c, 38).stage, FreshnessStage.useSoon);
      expect(f(c, 42).stage, FreshnessStage.past);
    });

    test('filter beans rest 5 days, omni 7', () {
      expect(Freshness.restDaysFor(Coffee(name: 'F', bestFor: {BrewTarget.filter})), 5);
      expect(Freshness.restDaysFor(Coffee(name: 'O', bestFor: {BrewTarget.omni})), 7);
      expect(Freshness.restDaysFor(Coffee(name: 'G', form: CoffeeForm.ground)), 0);
    });

    test('opening the bag shortens the window; ground coffee goes flat fast', () {
      final beans = Coffee(name: 'B', bestFor: {BrewTarget.filter});
      final opened = roast.add(const Duration(days: 6));
      expect(f(beans, 10, opened: opened).bestUntil, roast.add(const Duration(days: 36)));

      final ground = Coffee(name: 'G', form: CoffeeForm.ground);
      expect(f(ground, 0).stage, FreshnessStage.peak);
      expect(f(ground, 9, opened: roast.add(const Duration(days: 2))).stage, FreshnessStage.past);
    });

    test('no roast date, no freshness', () {
      expect(Freshness.of(Coffee(name: 'X'), roastDate: null), isNull);
    });
  });

  group('per-drink defaults', () {
    test('templates carry standard starting values; grind is never prefilled', () {
      final e = Equipment.fromTemplate(EquipmentType.espressoMachine, name: 'Gaggia');
      expect(e.defaultsFor('Espresso'), {'dose': 18, 'yield': 36, 'time': 28, 'water_temp': 93});
      final v60 = Equipment.fromTemplate(EquipmentType.pourOver, name: 'V60');
      expect(v60.defaultsFor('Filter')['water'], 250);
      for (final t in EquipmentType.values) {
        for (final d in templateFor(t).defaults.values) {
          expect(d.containsKey('grind'), isFalse);
        }
      }
      expect(magnificaStartPreset().defaultsFor('Espresso')['volume'], 40);
    });

    test('defaults survive save/load', () async {
      sqfliteFfiInit();
      final repo = CoffeeRepository(await AppDatabase.open(databaseFactoryFfi, inMemoryDatabasePath));
      final e = Equipment.fromTemplate(EquipmentType.immersion, name: 'Press');
      e.drinkDefaults['Regular']!['dose'] = 22;
      final id = await repo.saveEquipment(e);
      expect((await repo.getEquipment(id))!.defaultsFor('Regular')['dose'], 22);
      await repo.close();
    });

    test('v2 databases upgrade to v3 with standard defaults', () async {
      sqfliteFfiInit();
      final path =
          '${Directory.systemTemp.path}/remembrew_v2_test_${DateTime.now().microsecondsSinceEpoch}.db';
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
              final row = magnificaStartPreset().toRow()..remove('defaults_json');
              await db.insert('equipment', row);
            },
          ));
      await v2.close();

      final db = await AppDatabase.open(databaseFactoryFfi, path);
      final repo = CoffeeRepository(db);
      final e = (await repo.listEquipment()).single;
      expect(e.defaultsFor('Long')['volume'], 90);
      await repo.close();
      File(path).deleteSync();
    });
  });
}
