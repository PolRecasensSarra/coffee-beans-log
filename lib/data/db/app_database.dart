import 'package:sqflite/sqflite.dart';

/// SQLite schema and opening logic. The [DatabaseFactory] is injectable so
/// tests can run against an in-memory FFI database.
class AppDatabase {
  static const int schemaVersion = 1;
  static const String fileName = 'coffee_beans_log.db';

  static Future<Database> open(DatabaseFactory factory, String path) {
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) => _create(db),
      ),
    );
  }

  static Future<void> _create(Database db) async {
    final batch = db.batch();
    batch.execute('''
      CREATE TABLE coffees (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        roaster TEXT,
        barcode TEXT,
        form TEXT NOT NULL,
        photo_path TEXT,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        is_specialty INTEGER NOT NULL DEFAULT 0,
        sca_score REAL,
        roast_level TEXT,
        process TEXT,
        altitude_min INTEGER,
        altitude_max INTEGER,
        varieties TEXT,
        species TEXT,
        arabica_percent INTEGER,
        composition TEXT NOT NULL,
        is_decaf INTEGER NOT NULL DEFAULT 0,
        producer TEXT,
        harvest TEXT,
        best_for TEXT,
        roaster_notes TEXT,
        rating REAL,
        aroma_tags TEXT,
        aroma_notes TEXT,
        flavor_tags TEXT,
        flavor_notes TEXT,
        acidity INTEGER,
        body INTEGER,
        sweetness INTEGER,
        bitterness INTEGER,
        aftertaste INTEGER,
        personal_notes TEXT,
        would_buy_again INTEGER,
        source_url TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    batch.execute('CREATE INDEX idx_coffees_barcode ON coffees(barcode)');
    batch.execute('''
      CREATE TABLE coffee_origins (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        coffee_id INTEGER NOT NULL REFERENCES coffees(id) ON DELETE CASCADE,
        country_code TEXT NOT NULL,
        region TEXT,
        position INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute(
        'CREATE INDEX idx_origins_coffee ON coffee_origins(coffee_id)');
    batch.execute('''
      CREATE TABLE purchases (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        coffee_id INTEGER NOT NULL REFERENCES coffees(id) ON DELETE CASCADE,
        date INTEGER NOT NULL,
        price REAL,
        currency TEXT NOT NULL DEFAULT 'EUR',
        weight_g INTEGER,
        shop TEXT,
        roast_date INTEGER,
        opened_date INTEGER,
        notes TEXT
      )''');
    batch.execute('CREATE INDEX idx_purchases_coffee ON purchases(coffee_id)');
    batch.execute('''
      CREATE TABLE brew_settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        coffee_id INTEGER NOT NULL REFERENCES coffees(id) ON DELETE CASCADE,
        drink_type TEXT NOT NULL,
        temperature INTEGER NOT NULL,
        coffee_amount INTEGER NOT NULL,
        grind_level INTEGER NOT NULL,
        volume_ml INTEGER,
        notes TEXT,
        rating REAL,
        UNIQUE(coffee_id, drink_type)
      )''');
    await batch.commit(noResult: true);
  }
}
