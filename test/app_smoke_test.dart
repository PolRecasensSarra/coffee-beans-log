import 'package:coffee_beans_log/core/providers.dart';
import 'package:coffee_beans_log/data/coffee_repository.dart';
import 'package:coffee_beans_log/data/db/app_database.dart';
import 'package:coffee_beans_log/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  testWidgets('app starts on an empty library and switches theme', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    sqfliteFfiInit();
    final db = await tester.runAsync(
        () => AppDatabase.open(databaseFactoryFfiNoIsolate, inMemoryDatabasePath));
    final repo = CoffeeRepository(db!);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        sharedPrefsProvider.overrideWithValue(prefs),
      ],
      child: const CoffeeBeansLogApp(),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }

    expect(find.text('My coffees'), findsOneWidget);
    expect(find.text('Your coffee shelf is empty'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    expect(prefs.getString('themeMode'), 'dark');
  });
}
