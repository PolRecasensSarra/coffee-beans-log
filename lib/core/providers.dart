import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/backup_service.dart';
import '../data/coffee_repository.dart';
import '../data/remote/coffee_db_client.dart';
import '../data/remote/open_food_facts_client.dart';
import '../domain/coffee_filter.dart';
import '../domain/enums.dart';
import '../domain/equipment.dart';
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
    this.coffeeDbApiKey = '',
    this.currency = 'EUR',
    this.freshness = false,
    this.freshnessNotifications = false,
  });

  final ThemeMode themeMode;
  final String coffeeDbApiKey;
  final String currency;

  /// Freshness is always shown when a bag has a roast date. Kept for
  /// compatibility with saved preferences; not used any more.
  final bool freshness;

  /// Optional Android reminders about freshness.
  final bool freshnessNotifications;

  bool get hasCoffeeDb => coffeeDbApiKey.trim().isNotEmpty;

  AppSettings copyWith({
    ThemeMode? themeMode,
    String? coffeeDbApiKey,
    String? currency,
    bool? freshness,
    bool? freshnessNotifications,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        coffeeDbApiKey: coffeeDbApiKey ?? this.coffeeDbApiKey,
        currency: currency ?? this.currency,
        freshness: freshness ?? this.freshness,
        freshnessNotifications: freshnessNotifications ?? this.freshnessNotifications,
      );
}

class SettingsNotifier extends Notifier<AppSettings> {
  static const _theme = 'themeMode';
  static const _key = 'coffeeDbApiKey';
  static const _currency = 'currency';
  static const freshnessKey = 'freshness';
  static const freshnessNotificationsKey = 'freshnessNotifications';

  /// Grinder range of the v1 Magnifica-only settings; only read once when
  /// the database is migrated to equipment.
  static const legacyGrindMaxKey = 'grindMax';

  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  @override
  AppSettings build() {
    final p = ref.watch(sharedPrefsProvider);
    return AppSettings(
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == p.getString(_theme),
        orElse: () => ThemeMode.system,
      ),
      coffeeDbApiKey: p.getString(_key) ?? '',
      currency: p.getString(_currency) ?? 'EUR',
      freshness: p.getBool(freshnessKey) ?? false,
      freshnessNotifications: p.getBool(freshnessNotificationsKey) ?? false,
    );
  }

  Future<void> setFreshness(bool v) async {
    await _prefs.setBool(freshnessKey, v);
    if (!v) await _prefs.setBool(freshnessNotificationsKey, false);
    state = state.copyWith(freshness: v, freshnessNotifications: v ? null : false);
  }

  Future<void> setFreshnessNotifications(bool v) async {
    await _prefs.setBool(freshnessNotificationsKey, v);
    state = state.copyWith(freshnessNotifications: v);
  }

  Future<void> setThemeMode(ThemeMode m) async {
    await _prefs.setString(_theme, m.name);
    state = state.copyWith(themeMode: m);
  }

  Future<void> setCoffeeDbApiKey(String v) async {
    await _prefs.setString(_key, v.trim());
    state = state.copyWith(coffeeDbApiKey: v.trim());
  }

  Future<void> setCurrency(String v) async {
    await _prefs.setString(_currency, v);
    state = state.copyWith(currency: v);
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
  CoffeeFilter build() => const CoffeeFilter(shelf: ShelfView.onShelf);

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

final equipmentListProvider = FutureProvider<List<Equipment>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(repositoryProvider).listEquipment();
});

/// A recipe with its full coffee detail (other recipes, purchases…).
final recipeDetailProvider =
    FutureProvider.family<(Recipe, CoffeeDetail)?, int>((ref, id) async {
  ref.watch(dataRevisionProvider);
  final repo = ref.watch(repositoryProvider);
  final recipe = await repo.getRecipe(id);
  if (recipe == null) return null;
  final detail = await repo.getDetail(recipe.coffeeId);
  return detail == null ? null : (recipe, detail);
});

final allRecipesProvider = FutureProvider<List<RecipeListItem>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(repositoryProvider).listAllRecipes();
});

final statsProvider = FutureProvider<LibraryStats>((ref) {
  ref.watch(dataRevisionProvider);
  final currency = ref.watch(settingsProvider.select((s) => s.currency));
  return ref.watch(repositoryProvider).stats(currency: currency);
});
