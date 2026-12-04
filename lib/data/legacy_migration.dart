import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../domain/enums.dart';
import '../domain/equipment.dart';

/// Converts one v1 `brew_settings` row (Magnifica-only) into a recipe row
/// for [equipmentId]. Returns null for rows without a coffee.
Map<String, Object?>? legacyBrewToRecipeRow(
    Map<String, Object?> row, int equipmentId, {int? coffeeId}) {
  final coffee = coffeeId ?? (row['coffee_id'] as num?)?.toInt();
  if (coffee == null) return null;
  final drinkName = row['drink_type'] as String?;
  final drink = LegacyDrink.values
      .firstWhere((d) => d.name == drinkName, orElse: () => LegacyDrink.espresso)
      .label;
  return Recipe(
    coffeeId: coffee,
    equipmentId: equipmentId,
    drink: drink,
    values: {
      if (row['temperature'] != null) 'temperature': row['temperature'],
      if (row['coffee_amount'] != null) 'strength': row['coffee_amount'],
      if (row['grind_level'] != null) 'grind': row['grind_level'],
      if (row['volume_ml'] != null) 'volume': row['volume_ml'],
    },
    notes: row['notes'] as String?,
    rating: (row['rating'] as num?)?.toDouble(),
  ).toRow();
}

/// v2 → v3: give existing equipment the standard volume of each drink.
Future<void> fillStandardVolumes(DatabaseExecutor db) async {
  for (final row in await db.query('equipment')) {
    final e = Equipment.fromRow(row);
    final key = e.volumeParam?.key;
    if (e.drinkVolumes.isNotEmpty || key == null) continue;
    final volumes = {
      for (final d in standardDefaultsFor(e).entries)
        if (d.value[key] is num) d.key: d.value[key],
    };
    await db.update('equipment', {'defaults_json': jsonEncode(volumes)},
        where: 'id = ?', whereArgs: [e.id]);
  }
}

/// v4 → v5: drinks keep only their volume. Each drink's default values
/// become just the ml it pours; recipes are not touched.
Future<void> keepOnlyDrinkVolumes(DatabaseExecutor db) async {
  for (final row in await db.query('equipment')) {
    final e = Equipment.fromRow(row);
    await db.update('equipment', {'defaults_json': jsonEncode(e.drinkVolumes)},
        where: 'id = ?', whereArgs: [e.id]);
  }
}

/// v5 → v6: farm, altitude and varieties move from the coffee to its first
/// origin (unless that origin already has its own). Coffees without any
/// origin keep them on the coffee. Also run after restoring a backup, so
/// older backups end up in the same shape. Safe to run more than once.
Future<void> moveOriginDetails(DatabaseExecutor db) async {
  final rows = await db.rawQuery(
      'SELECT c.id, c.producer, c.altitude_min, c.altitude_max, c.varieties, '
      '(SELECT o.id FROM coffee_origins o WHERE o.coffee_id = c.id '
      'ORDER BY o.position, o.id LIMIT 1) AS first_origin '
      'FROM coffees c '
      'WHERE (c.producer IS NOT NULL OR c.altitude_min IS NOT NULL '
      'OR c.altitude_max IS NOT NULL OR c.varieties IS NOT NULL) '
      'AND EXISTS (SELECT 1 FROM coffee_origins o WHERE o.coffee_id = c.id)');
  for (final r in rows) {
    await db.rawUpdate(
        'UPDATE coffee_origins SET producer = ?, altitude_min = ?, altitude_max = ?, '
        'varieties = ? WHERE id = ? AND producer IS NULL AND altitude_min IS NULL '
        'AND altitude_max IS NULL AND varieties IS NULL',
        [r['producer'], r['altitude_min'], r['altitude_max'], r['varieties'], r['first_origin']]);
    await db.update(
        'coffees',
        {'producer': null, 'altitude_min': null, 'altitude_max': null, 'varieties': null},
        where: 'id = ?',
        whereArgs: [r['id']]);
  }
}

/// v1 → v2 database upgrade: creates the "Magnifica Start" equipment and
/// turns every saved Magnifica setting into a recipe, then drops the old
/// table. The equipment is always created: v1 was built for that machine.
Future<void> migrateBrewSettingsTable(DatabaseExecutor db, {int grindMax = 13}) async {
  final exists = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'brew_settings'");
  if (exists.isEmpty) return;
  final rows = await db.query('brew_settings');
  final equipmentId =
      await db.insert('equipment', magnificaStartPreset(grindMax: grindMax).toRow());
  for (final r in rows) {
    final recipe = legacyBrewToRecipeRow(r, equipmentId);
    if (recipe != null) await db.insert('recipes', recipe);
  }
  await db.execute('DROP TABLE brew_settings');
}
