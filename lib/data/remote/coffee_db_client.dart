import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/enums.dart';
import '../../domain/models.dart';
import 'lookup_result.dart';

/// Optional client for coffeeDB (https://coffeedb.pro), a public catalogue of
/// specialty coffee lots. Free for non-commercial use with a personal API
/// key and a visible "Data by coffeeDB" credit.
class CoffeeDbClient {
  CoffeeDbClient({required this.apiKey, http.Client? client})
      : _client = client ?? http.Client();

  final String apiKey;
  final http.Client _client;

  static const _host = 'www.coffeedb.pro';
  static const homepage = 'https://coffeedb.pro';

  Future<List<LookupResult>> search(String query, {int limit = 20}) async {
    final uri = Uri.https(_host, '/api/v1/coffee-lots', {
      'search': query,
      'limit': '$limit',
    });
    final http.Response res;
    try {
      res = await _client.get(uri, headers: {
        'X-API-Key': apiKey,
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 15));
    } catch (_) {
      throw LookupException('Could not reach coffeeDB. Check your connection.');
    }
    if (res.statusCode == 401 || res.statusCode == 403) {
      throw LookupException('coffeeDB rejected the API key. Check it in Settings.');
    }
    if (res.statusCode == 429) {
      throw LookupException('coffeeDB rate limit reached. Try again later.');
    }
    if (res.statusCode != 200) {
      throw LookupException('coffeeDB error (${res.statusCode}).');
    }
    final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final data = (json['data'] as List?) ?? const [];
    return [for (final lot in data.cast<Map<String, dynamic>>()) parseLot(lot)];
  }

  static RoastLevel? _roast(String? v) => switch (v) {
        'light' => RoastLevel.light,
        'medium-light' => RoastLevel.mediumLight,
        'medium' => RoastLevel.medium,
        'medium-dark' => RoastLevel.mediumDark,
        'dark' => RoastLevel.dark,
        _ => null,
      };

  static ProcessMethod? _process(String? v) {
    if (v == null) return null;
    final s = v.toLowerCase();
    if (s.contains('carbonic')) return ProcessMethod.carbonicMaceration;
    if (s.contains('anaerobic')) return ProcessMethod.anaerobic;
    if (s.contains('honey')) return ProcessMethod.honey;
    if (s.contains('wet-hulled') || s.contains('giling')) {
      return ProcessMethod.wetHulled;
    }
    if (s.contains('natural') || s.contains('dry')) return ProcessMethod.natural;
    if (s.contains('wash')) return ProcessMethod.washed;
    if (s.contains('experimental') || s.contains('ferment')) {
      return ProcessMethod.experimental;
    }
    return ProcessMethod.other;
  }

  static String _titleCase(String s) => s
      .split(RegExp(r'[\s_-]+'))
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');

  /// "sl28" -> "SL28", "pink-bourbon" -> "Pink Bourbon".
  static String _varietyFromId(String id) =>
      RegExp(r'^[a-z]{1,3}\d+$').hasMatch(id) ? id.toUpperCase() : _titleCase(id);

  static LookupResult parseLot(Map<String, dynamic> lot) {
    final country = (lot['country_code'] as String?)?.toUpperCase();
    final region = [lot['region'], lot['subregion']]
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .join(', ');
    final varietyName = (lot['varieties'] is Map)
        ? (lot['varieties']['name'] as String?)
        : null;
    final processName = (lot['processing_methods'] is Map)
        ? (lot['processing_methods']['name'] as String?)
        : null;
    final producer = (lot['producers'] is Map)
        ? lot['producers']['name'] as String?
        : (lot['farms'] is Map ? lot['farms']['name'] as String? : null);
    final roastRaw = lot['roast_level'] as String?;
    final altitude = (lot['altitude_masl'] as num?)?.toInt();
    final score = (lot['cupping_score'] as num?)?.toDouble();
    final harvestYear = lot['harvest_year'];

    return LookupResult(
      source: LookupSource.coffeeDb,
      imageUrl: lot['image_url'] as String?,
      coffee: Coffee(
        name: (lot['name'] as String?) ?? '',
        roaster: lot['roaster_name'] as String?,
        isSpecialty: true,
        scaScore: (score != null && score > 0) ? score : null,
        roastLevel: _roast(roastRaw),
        bestFor: roastRaw == 'omni' ? {BrewTarget.omni} : {},
        process: _process(processName ?? lot['process_id'] as String?),
        altitudeMin: altitude,
        altitudeMax: altitude,
        varieties: varietyName ??
            ((lot['variety_id'] as String?) == null
                ? null
                : _varietyFromId(lot['variety_id'] as String)),
        producer: producer,
        harvest: harvestYear == null
            ? null
            : [lot['harvest_month'], harvestYear].whereType<Object>().join(' '),
        roasterNotes: [
          for (final n in ((lot['tasting_notes'] as List?) ?? const []))
            _titleCase(n.toString()),
        ],
        species: Species.arabica,
        sourceUrl: lot['coffeedb_url'] as String?,
        origins: country == null
            ? []
            : [Origin(countryCode: country, region: region.isEmpty ? null : region)],
      ),
    );
  }
}
