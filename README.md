# Remembrew ☕

[![CI](https://github.com/PolRecasensSarra/coffee-beans-log/actions/workflows/ci.yml/badge.svg)](https://github.com/PolRecasensSarra/coffee-beans-log/actions/workflows/ci.yml)

A personal Android app (Flutter) to keep a database of every coffee you buy — whole bean or ground — with a specialty-roaster style coffee sheet, your own tasting notes and how you brew it on each of your machines and brewers.

## Features

- **Add coffees three ways**: scan the bag barcode, search by name, or enter it manually.
- **Public data lookups**
  - [Open Food Facts](https://world.openfoodfacts.org) (open data, ODbL, no key) for barcode and name lookup: name, brand, photo, weight, ground/whole bean, decaf, origin.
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
    remote/                 Open Food Facts client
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

## CI and releases

**CI** ([.github/workflows/ci.yml](.github/workflows/ci.yml)) runs on every pull request and push to `main`:

- `checks`: `flutter analyze --fatal-infos`, `flutter test --coverage` and a line-coverage floor ([ci/check_coverage.dart](ci/check_coverage.dart); raise `defaultMin` as coverage grows).
- `build-debug`: builds a debug APK to catch Gradle/manifest breakage.

Run the same checks locally:

```sh
flutter analyze --fatal-infos
flutter test --coverage
dart run ci/check_coverage.dart
```

**Merging is blocked when CI fails** through a ruleset on `main` (GitHub → Settings → Rules → Rulesets → New branch ruleset): enforcement *Active*, no bypass list, target the default branch, and enable *Restrict deletions*, *Block force pushes*, *Require a pull request before merging* and *Require status checks to pass* (add `checks` and `build-debug`, tick *Require branches to be up to date*).

**Releases** ([.github/workflows/release.yml](.github/workflows/release.yml)): pushing a tag `vX.Y.Z` re-runs CI, checks the tag matches `version:` in `pubspec.yaml`, builds a signed APK and App Bundle and publishes a GitHub Release whose notes list the commits since the previous tag, grouped into New, Improvements, Fixes and Maintenance ([ci/release_notes.sh](ci/release_notes.sh)). Tags with a suffix (`v1.2.0-rc.1`) become pre-releases.

1. Bump `version:` in `pubspec.yaml` in a PR and merge it.
2. `git tag v1.2.0 && git push origin v1.2.0`

Signing uses an upload keystore kept out of git (`*.jks` and `key.properties` are ignored). Create it once and **back it up** — losing it means updates can no longer install over the old app:

```sh
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

For local signed builds, put it in `android/app/` and create `android/key.properties` with `storeFile=upload-keystore.jks`, `storePassword`, `keyAlias` and `keyPassword`. Without that file release builds use the debug key. For CI add these repository secrets (Settings → Secrets and variables → Actions):

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | the keystore as base64 (`[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks"))` in PowerShell) |
| `ANDROID_KEYSTORE_PASSWORD` | keystore password |
| `ANDROID_KEY_ALIAS` | `upload` |
| `ANDROID_KEY_PASSWORD` | key password |

## Data sources and credits

- Product data © Open Food Facts contributors, available under the [Open Database License](https://opendatacommons.org/licenses/odbl/1-0/).
- Flavour categories based on the SCA / WCR Coffee Taster's Flavor Wheel.

This project is not affiliated with De'Longhi.

## License

[MIT](LICENSE)
