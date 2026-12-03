import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:remembrew/data/coffee_repository.dart';
import 'package:remembrew/data/db/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A fresh repository, closed automatically after the test.
///
/// Every in-memory open shares one database (sqflite keeps a single instance
/// per path), so a test that needs a second, separate library must pass
/// [separate]: it then lives in its own temp file.
Future<CoffeeRepository> openTestRepo({bool separate = false}) async {
  sqfliteFfiInit();
  final path = separate ? tempDbPath('repo') : inMemoryDatabasePath;
  final repo = CoffeeRepository(await AppDatabase.open(databaseFactoryFfi, path));
  addTearDown(() async {
    if (repo.db.isOpen) await repo.close();
  });
  return repo;
}

/// A unique database file in the system temp folder, deleted after the test
/// (even when it fails).
String tempDbPath(String name) {
  final path = '${Directory.systemTemp.path}/remembrew_${name}_'
      '${DateTime.now().microsecondsSinceEpoch}.db';
  addTearDown(() {
    final f = File(path);
    if (f.existsSync()) f.deleteSync();
  });
  return path;
}
