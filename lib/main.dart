import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'core/providers.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'data/coffee_repository.dart';
import 'data/db/app_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dbPath = p.join(await getDatabasesPath(), AppDatabase.fileName);
  final db = await AppDatabase.open(databaseFactory, dbPath);
  final prefs = await SharedPreferences.getInstance();

  runApp(ProviderScope(
    overrides: [
      repositoryProvider.overrideWithValue(CoffeeRepository(db)),
      sharedPrefsProvider.overrideWithValue(prefs),
    ],
    child: const CoffeeBeansLogApp(),
  ));
}

class CoffeeBeansLogApp extends ConsumerWidget {
  const CoffeeBeansLogApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    return MaterialApp.router(
      title: 'Coffee Beans Log',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: appRouter,
    );
  }
}
