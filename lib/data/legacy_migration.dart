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

/// v5 → v8: farm, altitude, varieties and harvest move from the coffee to
/// its first origin. Each value fills the origin only where it has none of
/// its own (altitude as a min–max pair). The process goes to every origin
/// without one. Coffees without any origin keep them on the coffee. Also run after restoring a backup, so older backups
/// end up in the same shape. Safe to run more than once.
Future<void> moveOriginDetails(DatabaseExecutor db) async {
  const fields = ['producer', 'altitude_min', 'altitude_max', 'varieties', 'harvest'];
  final coffees = await db.rawQuery(
      'SELECT c.id, ${fields.map((f) => 'c.$f').join(', ')} FROM coffees c '
      'WHERE (${fields.map((f) => 'c.$f IS NOT NULL').join(' OR ')}) '
      'AND EXISTS (SELECT 1 FROM coffee_origins o WHERE o.coffee_id = c.id)');
  for (final c in coffees) {
    final origin = (await db.query('coffee_origins',
            where: 'coffee_id = ?', whereArgs: [c['id']], orderBy: 'position, id', limit: 1))
        .single;
    final noAltitude = origin['altitude_min'] == null && origin['altitude_max'] == null;
    final update = <String, Object?>{
      for (final f in ['producer', 'varieties', 'harvest'])
        if (origin[f] == null && c[f] != null) f: c[f],
      if (noAltitude) ...{'altitude_min': c['altitude_min'], 'altitude_max': c['altitude_max']},
    };
    if (update.isNotEmpty) {
      await db.update('coffee_origins', update, where: 'id = ?', whereArgs: [origin['id']]);
    }
    await db.update('coffees', {for (final f in fields) f: null},
        where: 'id = ?', whereArgs: [c['id']]);
  }

  // v8: the process described the whole coffee, so every origin without a
  // process of its own takes it.
  await db.rawUpdate(
      'UPDATE coffee_origins SET process = '
      '(SELECT c.process FROM coffees c WHERE c.id = coffee_origins.coffee_id) '
      'WHERE process IS NULL AND coffee_id IN '
      '(SELECT id FROM coffees WHERE process IS NOT NULL)');
  await db.rawUpdate(
      'UPDATE coffees SET process = NULL WHERE process IS NOT NULL '
      'AND EXISTS (SELECT 1 FROM coffee_origins o WHERE o.coffee_id = coffees.id)');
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
