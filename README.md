# Remembrew ☕

A personal Android app (Flutter) to keep a database of every coffee you buy — whole bean or ground — with a specialty-roaster style coffee sheet, your own tasting notes and how you brew it on each of your machines and brewers.

## Features

- **Add coffees three ways**: scan the bag barcode, search by name, or enter it manually.
- **Public data lookups**
  - [Open Food Facts](https://world.openfoodfacts.org) (open data, ODbL, no key) for barcode and name lookup: name, brand, photo, weight, ground/whole bean, decaf, origin.
  - [coffeeDB](https://coffeedb.pro) (optional, free non-commercial API key) to search specialty coffee lots by name: roaster, country, region, process, variety, altitude, cupping score and tasting notes.
  - Scanning a barcode you already own opens that coffee or logs a new purchase.
- **Coffee sheet** styled like specialty roasters: hero photo, roaster's tasting notes, roast scale, SCA badge, origin/region/altitude/process/variety/producer/harvest grid, "recommended for" (espresso, milk drinks, filter, French press, AeroPress, moka pot, cold brew, omni), sensory radar.
- **Specialty data**: specialty yes/no, SCA score, roast level, process, altitude range, origins (multi-country blends with regions), variety, producer, harvest, species and % arabica, single origin/blend, decaf.
- **My tasting**: rating (half stars), acidity, body, sweetness, bitterness, aftertaste, aroma and flavour tags from the SCA flavour wheel (plus custom ones), free notes, "would buy again".
- **My equipment** — add any machine or brewer (super-automatic, espresso machine, pour-over, immersion, moka pot or your own) starting from a template, then customise its settings (levels, numbers with units, grind scale, text or option lists), drinks and grinder.
- **How I brew it** — recipes per coffee: equipment + drink + the values of that equipment's settings, with notes, rating, variants (e.g. a second espresso recipe) and a favourite recipe shown in the library. Filter the library by "Brewed with".
- **Purchase history**: date, price, weight, shop, roast date, opened date, price per kg.
- **Search & filters**: free text (name, roaster, country, region, variety, notes, barcode) plus filters by country, specialty, roast level, acidity, body, flavour family, process, form, best for, SCA score, altitude, rating, decaf, single origin/blend, roaster, favourites and "would buy again". Sort by recent, rating, SCA score, name or last purchase.
- **Stats**: coffees, specialty count, money spent, kg bought, average rating, origins, roast levels, processes, top rated.
- **Light and dark mode** (or follow the system).
- **Backup**: export the whole library (photos included) as a JSON file and share it to Drive, email…; import it back with merge or replace.

All data is stored locally in SQLite on the phone.

## Tech stack

| Concern | Package |
|---|---|
| State | `flutter_riverpod` |
| Navigation | `go_router` |
| Database | `sqflite` (SQLite) |
| Barcode scanner | `mobile_scanner` |
| HTTP | `http` |
| Charts | `fl_chart` |
| Photos | `image_picker`, `path_provider` |
| Backup | `file_picker`, `share_plus` |
| Preferences | `shared_preferences` |

## Project structure

```
lib/
  main.dart                 App entry: opens the DB, theme, router
  core/                     Providers, router, theme
  domain/                   Models, enums, filters, countries, flavour wheel
  data/
    coffee_repository.dart  All SQL queries and writes
    db/                     Schema and filter → SQL translation
    remote/                 Open Food Facts and coffeeDB clients
    backup_service.dart     JSON export / import
    photo_storage.dart      Bag photos in app storage
  features/
    library/                List, search bar, filters
    detail/                 Coffee sheet, machine settings, purchases
    edit/                   Add / edit form
    scanner/  lookup/  settings/  stats/
test/                       Repository, filter, backup and parser tests
```

## Getting started

Requirements: Flutter 3.38+ (Dart 3.10+), Android SDK, a device or emulator with Android 6.0+ (API 23).

```bash
flutter pub get
flutter run            # on a connected Android device
flutter test           # unit and widget tests
flutter build apk      # release APK in build/app/outputs/flutter-apk/
```

### Optional: coffeeDB

Request a free non-commercial API key at [coffeedb.pro](https://coffeedb.pro) and paste it in **Settings → coffeeDB API key**. The key is stored only on your phone. Data imported from coffeeDB is credited in the app as required by its terms.

## Data sources and credits

- Product data © Open Food Facts contributors, available under the [Open Database License](https://opendatacommons.org/licenses/odbl/1-0/).
- Specialty coffee data by [coffeeDB](https://coffeedb.pro). Images and descriptions belong to the roasters.
- Flavour categories based on the SCA / WCR Coffee Taster's Flavor Wheel.

This project is not affiliated with De'Longhi.

## License

[MIT](LICENSE)
