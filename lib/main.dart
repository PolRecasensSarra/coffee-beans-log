import 'package:flutter/gestures.dart';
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
  final prefs = await SharedPreferences.getInstance();
  final db = await AppDatabase.open(databaseFactory, dbPath,
      legacyGrindMax: prefs.getInt(SettingsNotifier.legacyGrindMaxKey) ?? 13);

  runApp(ProviderScope(
    overrides: [
      repositoryProvider.overrideWithValue(CoffeeRepository(db)),
      sharedPrefsProvider.overrideWithValue(prefs),
    ],
    child: const RemembrewApp(),
  ));
}

class RemembrewApp extends ConsumerWidget {
  const RemembrewApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    return MaterialApp.router(
      title: 'Remembrew',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      // Lets horizontal lists (quick filters, chips) be dragged with a mouse
      // or trackpad too, not only with a finger.
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      routerConfig: appRouter,
    );
  }
}
