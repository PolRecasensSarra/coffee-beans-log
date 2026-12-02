import 'dart:async';

import 'package:sqflite/sqflite.dart';

import '../domain/coffee_filter.dart';
import '../domain/enums.dart';
import '../domain/models.dart';
import 'db/filter_query.dart';

/// Aggregated numbers for the Stats screen.
class LibraryStats {
  LibraryStats({
    required this.coffeeCount,
    required this.specialtyCount,
    required this.purchaseCount,
    required this.totalSpent,
    required this.totalKg,
    required this.averageRating,
    required this.byCountry,
    required this.byProcess,
    required this.byRoast,
    required this.topRated,
  });

  final int coffeeCount;
  final int specialtyCount;
  final int purchaseCount;
  final double totalSpent;
  final double totalKg;
  final double? averageRating;
  final Map<String, int> byCountry;
  final Map<ProcessMethod, int> byProcess;
  final Map<RoastLevel, int> byRoast;
  final List<Coffee> topRated;
}

/// All persistence for the personal coffee library.
class CoffeeRepository {
  CoffeeRepository(this.db);

  final Database db;
  final _changes = StreamController<int>.broadcast();
  int _revision = 0;

  /// Emits an increasing revision number after every write.
  Stream<int> get changes => _changes.stream;

  void _notify() => _changes.add(++_revision);

  Future<void> close() async {
    await _changes.close();
    await db.close();
  }

  // ---------------------------------------------------------------- queries

  Future<List<CoffeeListItem>> search(CoffeeFilter filter) async {
    final clause = buildFilterClause(filter);
    final rows = await db.rawQuery('''
      SELECT c.*,
        (SELECT MAX(p.date) FROM purchases p WHERE p.coffee_id = c.id) AS last_purchase,
        (SELECT COUNT(*) FROM purchases p WHERE p.coffee_id = c.id) AS purchase_count
      FROM coffees c
      WHERE ${clause.where}
      ORDER BY ${orderByFor(filter.sort, reversed: filter.sortReversed)}
    ''', clause.args);
    final origins = await _originsFor(rows.map((r) => r['id'] as int));
    return [
      for (final r in rows)
        CoffeeListItem(
          Coffee.fromRow(r, origins: origins[r['id']] ?? []),
          r['last_purchase'] == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(r['last_purchase'] as int),
          r['purchase_count'] as int? ?? 0,
        ),
    ];
  }

  Future<Map<int, List<Origin>>> _originsFor(Iterable<int> ids) async {
    final list = ids.toList();
    if (list.isEmpty) return {};
    final result = <int, List<Origin>>{};
    // SQLite has a limit on bound variables; chunk to be safe.
    for (var i = 0; i < list.length; i += 500) {
      final chunk = list.sublist(i, i + 500 > list.length ? list.length : i + 500);
      final rows = await db.query(
        'coffee_origins',
        where: 'coffee_id IN (${List.filled(chunk.length, '?').join(',')})',
        whereArgs: chunk,
        orderBy: 'position',
      );
      for (final r in rows) {
        result.putIfAbsent(r['coffee_id'] as int, () => []).add(Origin.fromRow(r));
      }
    }
    return result;
  }

  Future<Coffee?> getCoffee(int id) async {
    final rows = await db.query('coffees', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    final origins = await _originsFor([id]);
    return Coffee.fromRow(rows.first, origins: origins[id] ?? []);
  }

  Future<CoffeeDetail?> getDetail(int id) async {
    final coffee = await getCoffee(id);
    if (coffee == null) return null;
    final purchases = await db.query('purchases',
        where: 'coffee_id = ?', whereArgs: [id], orderBy: 'date DESC');
    final brews = await db
        .query('brew_settings', where: 'coffee_id = ?', whereArgs: [id]);
    return CoffeeDetail(
      coffee,
      purchases.map(Purchase.fromRow).toList(),
      {
        for (final b in brews.map(BrewSetting.fromRow)) b.drinkType: b,
      },
    );
  }

  Future<List<Coffee>> findByBarcode(String barcode) async {
    final rows = await db.query('coffees',
        where: 'barcode = ?', whereArgs: [barcode.trim()]);
    final origins = await _originsFor(rows.map((r) => r['id'] as int));
    return [
      for (final r in rows) Coffee.fromRow(r, origins: origins[r['id']] ?? []),
    ];
  }

  Future<List<String>> roasters() async {
    final rows = await db.rawQuery(
        "SELECT DISTINCT roaster FROM coffees WHERE roaster IS NOT NULL AND roaster != '' "
        'ORDER BY roaster COLLATE NOCASE');
    return rows.map((r) => r['roaster'] as String).toList();
  }

  Future<List<String>> usedCountryCodes() async {
    final rows = await db.rawQuery(
        'SELECT DISTINCT country_code FROM coffee_origins ORDER BY country_code');
    return rows.map((r) => r['country_code'] as String).toList();
  }

  Future<List<String>> shops() async {
    final rows = await db.rawQuery(
        "SELECT DISTINCT shop FROM purchases WHERE shop IS NOT NULL AND shop != '' "
        'ORDER BY shop COLLATE NOCASE');
    return rows.map((r) => r['shop'] as String).toList();
  }

  // ----------------------------------------------------------------- writes

  /// Inserts or updates a coffee with its origins. Returns its id.
  Future<int> saveCoffee(Coffee coffee) async {
    coffee.updatedAt = DateTime.now();
    final id = await db.transaction((txn) async {
      int id;
      if (coffee.id == null) {
        id = await txn.insert('coffees', coffee.toRow());
        coffee.id = id;
      } else {
        id = coffee.id!;
        await txn.update('coffees', coffee.toRow(),
            where: 'id = ?', whereArgs: [id]);
        await txn.delete('coffee_origins',
            where: 'coffee_id = ?', whereArgs: [id]);
      }
      for (var i = 0; i < coffee.origins.length; i++) {
        await txn.insert('coffee_origins', coffee.origins[i].toRow(id, i));
      }
      return id;
    });
    _notify();
    return id;
  }

  Future<void> setFavorite(int id, bool value) async {
    await db.update('coffees', {'is_favorite': value ? 1 : 0},
        where: 'id = ?', whereArgs: [id]);
    _notify();
  }

  Future<void> deleteCoffee(int id) async {
    await db.delete('coffees', where: 'id = ?', whereArgs: [id]);
    _notify();
  }

  Future<int> savePurchase(Purchase p) async {
    final int id;
    if (p.id == null) {
      id = await db.insert('purchases', p.toRow());
      p.id = id;
    } else {
      id = p.id!;
      await db.update('purchases', p.toRow(), where: 'id = ?', whereArgs: [id]);
    }
    _notify();
    return id;
  }

  Future<void> deletePurchase(int id) async {
    await db.delete('purchases', where: 'id = ?', whereArgs: [id]);
    _notify();
  }

  /// One setting per coffee and drink: replaces any previous one.
  Future<void> saveBrew(BrewSetting b) async {
    final row = b.toRow()..remove('id');
    await db.insert('brew_settings', row,
        conflictAlgorithm: ConflictAlgorithm.replace);
    _notify();
  }

  Future<void> deleteBrew(int coffeeId, DrinkType drink) async {
    await db.delete('brew_settings',
        where: 'coffee_id = ? AND drink_type = ?',
        whereArgs: [coffeeId, drink.name]);
    _notify();
  }

  // ------------------------------------------------------------------ stats

  Future<LibraryStats> stats() async {
    int count(List<Map<String, Object?>> r) => (r.first.values.first as int?) ?? 0;
    final coffeeCount = count(await db.rawQuery('SELECT COUNT(*) FROM coffees'));
    final specialty = count(await db
        .rawQuery('SELECT COUNT(*) FROM coffees WHERE is_specialty = 1'));
    final purchaseRow = (await db.rawQuery(
            'SELECT COUNT(*) AS n, SUM(price) AS spent, SUM(weight_g) AS grams FROM purchases'))
        .first;
    final avg = (await db.rawQuery(
            'SELECT AVG(rating) AS a FROM coffees WHERE rating IS NOT NULL'))
        .first['a'] as num?;

    final byCountry = <String, int>{
      for (final r in await db.rawQuery(
          'SELECT country_code, COUNT(DISTINCT coffee_id) AS n FROM coffee_origins '
          'GROUP BY country_code ORDER BY n DESC'))
        r['country_code'] as String: r['n'] as int,
    };
    final byProcess = <ProcessMethod, int>{
      for (final r in await db.rawQuery(
          'SELECT process, COUNT(*) AS n FROM coffees WHERE process IS NOT NULL '
          'GROUP BY process ORDER BY n DESC'))
        enumByName(ProcessMethod.values, r['process'] as String,
            ProcessMethod.other): r['n'] as int,
    };
    final byRoast = <RoastLevel, int>{
      for (final r in await db.rawQuery(
          'SELECT roast_level, COUNT(*) AS n FROM coffees WHERE roast_level IS NOT NULL '
          'GROUP BY roast_level'))
        enumByName(RoastLevel.values, r['roast_level'] as String,
            RoastLevel.medium): r['n'] as int,
    };
    final topRows = await db.query('coffees',
        where: 'rating IS NOT NULL', orderBy: 'rating DESC', limit: 5);
    final origins = await _originsFor(topRows.map((r) => r['id'] as int));

    return LibraryStats(
      coffeeCount: coffeeCount,
      specialtyCount: specialty,
      purchaseCount: purchaseRow['n'] as int? ?? 0,
      totalSpent: (purchaseRow['spent'] as num?)?.toDouble() ?? 0,
      totalKg: ((purchaseRow['grams'] as num?)?.toDouble() ?? 0) / 1000,
      averageRating: avg?.toDouble(),
      byCountry: byCountry,
      byProcess: byProcess,
      byRoast: byRoast,
      topRated: [
        for (final r in topRows)
          Coffee.fromRow(r, origins: origins[r['id']] ?? []),
      ],
    );
  }

  // ----------------------------------------------------------------- backup

  /// Raw dump of every table, used by the backup service.
  Future<Map<String, List<Map<String, Object?>>>> dumpTables() async => {
        'coffees': await db.query('coffees'),
        'coffee_origins': await db.query('coffee_origins'),
        'purchases': await db.query('purchases'),
        'brew_settings': await db.query('brew_settings'),
      };

  /// Restores a dump. With [replace] every existing row is deleted first;
  /// otherwise coffees are added as new rows (ids are remapped) and coffees
  /// with the same name + roaster as an existing one are skipped.
  /// Returns the number of coffees imported.
  Future<int> restoreTables(
    Map<String, List<Map<String, Object?>>> data, {
    required bool replace,
  }) async {
    var imported = 0;
    await db.transaction((txn) async {
      final existing = <String>{};
      if (replace) {
        await txn.delete('coffees'); // cascades to children
      } else {
        for (final r in await txn.query('coffees', columns: ['name', 'roaster'])) {
          existing.add(_dedupeKey(r));
        }
      }
      final idMap = <int, int>{};
      for (final row in data['coffees'] ?? const <Map<String, Object?>>[]) {
        if (!replace && existing.contains(_dedupeKey(row))) continue;
        final copy = Map<String, Object?>.from(row)..remove('id');
        idMap[(row['id'] as num).toInt()] = await txn.insert('coffees', copy);
        imported++;
      }
      for (final table in ['coffee_origins', 'purchases', 'brew_settings']) {
        for (final row in data[table] ?? const <Map<String, Object?>>[]) {
          final newId = idMap[(row['coffee_id'] as num).toInt()];
          if (newId == null) continue;
          final copy = Map<String, Object?>.from(row)
            ..remove('id')
            ..['coffee_id'] = newId;
          await txn.insert(table, copy,
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
    _notify();
    return imported;
  }

  static String _dedupeKey(Map<String, Object?> r) =>
      '${(r['name'] as String? ?? '').trim().toLowerCase()}|'
      '${(r['roaster'] as String? ?? '').trim().toLowerCase()}';
}
