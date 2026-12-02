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

/// v2 → v3: give existing equipment the standard per-drink defaults.
Future<void> fillStandardDefaults(DatabaseExecutor db) async {
  for (final row in await db.query('equipment')) {
    final e = Equipment.fromRow(row);
    if (e.drinkDefaults.isNotEmpty) continue;
    await db.update('equipment', {'defaults_json': jsonEncode(standardDefaultsFor(e))},
        where: 'id = ?', whereArgs: [e.id]);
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
