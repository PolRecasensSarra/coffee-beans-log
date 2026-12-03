import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remembrew/core/providers.dart';
import 'package:remembrew/core/router.dart';
import 'package:remembrew/data/coffee_repository.dart';
import 'package:remembrew/data/db/app_database.dart';
import 'package:remembrew/domain/coffee_filter.dart';
import 'package:remembrew/domain/equipment.dart';
import 'package:remembrew/domain/models.dart';
import 'package:remembrew/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Pumps the whole app on a fresh in-memory library, at [location].
Future<CoffeeRepository> _pumpApp(WidgetTester tester,
    {String location = '/', Future<void> Function(CoffeeRepository)? seed}) async {
  await tester.binding.setSurfaceSize(const Size(500, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  sqfliteFfiInit();
  final repo = (await tester.runAsync(() async {
    final db = await AppDatabase.open(databaseFactoryFfiNoIsolate, inMemoryDatabasePath);
    final r = CoffeeRepository(db);
    // In-memory databases are shared: start every test empty.
    for (final c in await r.search(const CoffeeFilter())) {
      await r.deleteCoffee(c.coffee.id!);
    }
    if (seed != null) await seed(r);
    return r;
  }))!;
  addTearDown(() => tester.runAsync(repo.close));

  appRouter.go(location);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      repositoryProvider.overrideWithValue(repo),
      sharedPrefsProvider.overrideWithValue(prefs),
    ],
    child: const RemembrewApp(),
  ));
  await _settle(tester);
  return repo;
}

/// Lets database futures complete between frames.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _seedTwo(CoffeeRepository r) async {
  final id = await r.saveCoffee(Coffee(name: 'Kenya Nyeri', roaster: 'Nomad'));
  await r.savePurchase(Purchase(coffeeId: id, price: 14, currency: 'EUR', weightG: 250));
  await r.saveCoffee(Coffee(name: 'Brazil Cerrado', roaster: 'Right Side'));
}

void main() {
  group('library', () {
    testWidgets('lists coffees and filters by search', (tester) async {
      await _pumpApp(tester, seed: _seedTwo);
      expect(find.text('Kenya Nyeri'), findsOneWidget);
      expect(find.text('Brazil Cerrado'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'kenya');
      await _settle(tester);
      expect(find.text('Kenya Nyeri'), findsOneWidget);
      expect(find.text('Brazil Cerrado'), findsNothing);

      await tester.enterText(find.byType(TextField).first, 'zzz');
      await _settle(tester);
      expect(find.text('No coffees match'), findsOneWidget);
    });

    testWidgets('add button offers the ways to add a coffee', (tester) async {
      await _pumpApp(tester, seed: _seedTwo);
      await tester.tap(find.text('Add coffee'));
      await tester.pumpAndSettle();
      expect(find.text('Scan barcode'), findsOneWidget);
      expect(find.text('Search by name'), findsOneWidget);
      expect(find.text('Enter manually'), findsOneWidget);
    });
  });

  group('edit', () {
    testWidgets('name is required, then a new coffee is saved and opened', (tester) async {
      final repo = await _pumpApp(tester, location: '/add');
      await tester.tap(find.text('Save'));
      await _settle(tester);
      expect(find.text('Required'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, '  Ethiopia Guji ');
      await tester.tap(find.text('Save'));
      await _settle(tester);

      final saved = await tester.runAsync(() => repo.search(const CoffeeFilter()));
      expect(saved!.single.coffee.name, 'Ethiopia Guji');
      // Opens the detail screen of the new coffee.
      expect(find.text('Ethiopia Guji'), findsWidgets);
      expect(find.text('Required'), findsNothing);
    });
  });

  group('detail', () {
    testWidgets('shows a coffee and handles a missing one', (tester) async {
      late int id;
      await _pumpApp(tester, seed: (r) async => id = await r.saveCoffee(Coffee(name: 'Solo')));
      appRouter.go('/coffee/$id');
      await _settle(tester);
      expect(find.text('Solo'), findsWidgets);
      expect(find.text('No bag logged yet.'), findsOneWidget);

      appRouter.go('/coffee/999999');
      await _settle(tester);
      expect(find.text('Coffee not found'), findsOneWidget);
    });
  });

  group('stats', () {
    testWidgets('empty library shows the empty state', (tester) async {
      await _pumpApp(tester, location: '/stats');
      expect(find.text('No stats yet'), findsOneWidget);
    });

    testWidgets('with data it shows stats instead', (tester) async {
      await _pumpApp(tester, location: '/stats', seed: _seedTwo);
      expect(find.text('No stats yet'), findsNothing);
      expect(find.text('Stats'), findsWidgets);
    });
  });

  group('settings', () {
    testWidgets('shows the main sections', (tester) async {
      await _pumpApp(tester, location: '/settings');
      for (final t in ['My equipment', 'Currency', 'Export library', 'Import backup']) {
        await tester.scrollUntilVisible(find.text(t), 200,
            scrollable: find.byType(Scrollable).first);
        expect(find.text(t), findsOneWidget, reason: t);
      }
    });
  });

  group('equipment', () {
    testWidgets('a drink only asks for its volume', (tester) async {
      late int id;
      final repo = await _pumpApp(tester, seed: (r) async {
        id = await r.saveEquipment(magnificaStartPreset());
      });
      appRouter.push('/equipment/$id');
      await _settle(tester);
      expect(find.text('40 ml'), findsWidgets);
      await tester.tap(find.text('Espresso'));
      await tester.pumpAndSettle();
      expect(find.text('Espresso volume'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, '55');
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('55 ml'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await _settle(tester);
      final saved = (await tester.runAsync(() => repo.getEquipment(id)))!;
      expect(saved.drinkVolumes['Espresso'], 55);
    });
  });
}
