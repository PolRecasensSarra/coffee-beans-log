import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/backup_service.dart';
import '../data/coffee_repository.dart';
import '../data/remote/coffee_db_client.dart';
import '../data/remote/open_food_facts_client.dart';
import '../domain/coffee_filter.dart';
import '../domain/enums.dart';
import '../domain/models.dart';

/// Overridden in main() once the database is open.
final repositoryProvider = Provider<CoffeeRepository>(
  (ref) => throw UnimplementedError('repositoryProvider not overridden'),
);

/// Overridden in main() with the loaded SharedPreferences.
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPrefsProvider not overridden'),
);

/// Increases on every write, so read providers refresh automatically.
final dataRevisionProvider = StreamProvider<int>(
  (ref) => ref.watch(repositoryProvider).changes,
);

// ----------------------------------------------------------------- settings

class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.grindMax = MachineLimits.defaultGrindMax,
    this.coffeeDbApiKey = '',
    this.currency = 'EUR',
  });

  final ThemeMode themeMode;
  final int grindMax;
  final String coffeeDbApiKey;
  final String currency;

  bool get hasCoffeeDb => coffeeDbApiKey.trim().isNotEmpty;
}

class SettingsNotifier extends Notifier<AppSettings> {
  static const _theme = 'themeMode';
  static const _grind = 'grindMax';
  static const _key = 'coffeeDbApiKey';
  static const _currency = 'currency';

  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  @override
  AppSettings build() {
    final p = ref.watch(sharedPrefsProvider);
    return AppSettings(
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == p.getString(_theme),
        orElse: () => ThemeMode.system,
      ),
      grindMax: p.getInt(_grind) ?? MachineLimits.defaultGrindMax,
      coffeeDbApiKey: p.getString(_key) ?? '',
      currency: p.getString(_currency) ?? 'EUR',
    );
  }

  void _set(AppSettings s) => state = s;

  Future<void> setThemeMode(ThemeMode m) async {
    await _prefs.setString(_theme, m.name);
    _set(AppSettings(
        themeMode: m,
        grindMax: state.grindMax,
        coffeeDbApiKey: state.coffeeDbApiKey,
        currency: state.currency));
  }

  Future<void> setGrindMax(int v) async {
    await _prefs.setInt(_grind, v);
    _set(AppSettings(
        themeMode: state.themeMode,
        grindMax: v,
        coffeeDbApiKey: state.coffeeDbApiKey,
        currency: state.currency));
  }

  Future<void> setCoffeeDbApiKey(String v) async {
    await _prefs.setString(_key, v.trim());
    _set(AppSettings(
        themeMode: state.themeMode,
        grindMax: state.grindMax,
        coffeeDbApiKey: v.trim(),
        currency: state.currency));
  }

  Future<void> setCurrency(String v) async {
    await _prefs.setString(_currency, v);
    _set(AppSettings(
        themeMode: state.themeMode,
        grindMax: state.grindMax,
        coffeeDbApiKey: state.coffeeDbApiKey,
        currency: v));
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

// -------------------------------------------------------------- remote APIs

final openFoodFactsProvider = Provider((ref) => OpenFoodFactsClient());

/// Null when no coffeeDB API key is configured.
final coffeeDbProvider = Provider<CoffeeDbClient?>((ref) {
  final key = ref.watch(settingsProvider.select((s) => s.coffeeDbApiKey));
  return key.isEmpty ? null : CoffeeDbClient(apiKey: key);
});

final backupServiceProvider =
    Provider((ref) => BackupService(ref.watch(repositoryProvider)));

// ------------------------------------------------------------------ library

class FilterNotifier extends Notifier<CoffeeFilter> {
  @override
  CoffeeFilter build() => const CoffeeFilter();

  void update(CoffeeFilter f) => state = f;
  void setQuery(String q) => state = state.copyWith(query: q);
  void setSort(SortOption s, {bool reversed = false}) =>
      state = state.copyWith(sort: s, sortReversed: reversed);
  void clear() => state = state.clearFilters();
}

final filterProvider =
    NotifierProvider<FilterNotifier, CoffeeFilter>(FilterNotifier.new);

final coffeeListProvider = FutureProvider<List<CoffeeListItem>>((ref) {
  ref.watch(dataRevisionProvider);
  final filter = ref.watch(filterProvider);
  return ref.watch(repositoryProvider).search(filter);
});

final coffeeDetailProvider =
    FutureProvider.family<CoffeeDetail?, int>((ref, id) {
  ref.watch(dataRevisionProvider);
  return ref.watch(repositoryProvider).getDetail(id);
});

final roastersProvider = FutureProvider<List<String>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(repositoryProvider).roasters();
});

final usedCountriesProvider = FutureProvider<List<String>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(repositoryProvider).usedCountryCodes();
});

final shopsProvider = FutureProvider<List<String>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(repositoryProvider).shops();
});

final statsProvider = FutureProvider<LibraryStats>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(repositoryProvider).stats();
});
