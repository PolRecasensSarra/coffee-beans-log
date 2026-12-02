import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/countries.dart';
import '../../domain/enums.dart';
import '../../domain/models.dart';
import 'lookup_result.dart';

/// Client for the Open Food Facts public API (ODbL, no key required).
/// https://openfoodfacts.github.io/openfoodfacts-documentation/
class OpenFoodFactsClient {
  OpenFoodFactsClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _host = 'world.openfoodfacts.org';
  static const _userAgent = 'CoffeeBeansLog/1.0 (Android; open source app)';
  static const _fields =
      'code,product_name,generic_name,brands,image_front_url,image_url,'
      'quantity,product_quantity,categories_tags,labels_tags,origins,'
      'origins_tags,manufacturing_places';

  Map<String, String> get _headers => {'User-Agent': _userAgent};

  /// Returns null when the barcode is not in the database.
  Future<LookupResult?> byBarcode(String barcode) async {
    final uri = Uri.https(
        _host, '/api/v2/product/${barcode.trim()}.json', {'fields': _fields});
    final http.Response res;
    try {
      res = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 12));
    } catch (e) {
      throw LookupException('Could not reach Open Food Facts. Check your connection.');
    }
    if (res.statusCode == 404) return null;
    if (res.statusCode != 200) {
      throw LookupException('Open Food Facts error (${res.statusCode}).');
    }
    final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    if (json['status'] != 1 || json['product'] == null) return null;
    return parseProduct(json['product'] as Map<String, dynamic>,
        barcode: barcode.trim());
  }

  /// Free text search restricted to the "coffees" category.
  Future<List<LookupResult>> searchByName(String query) async {
    final uri = Uri.https(_host, '/cgi/search.pl', {
      'search_terms': query,
      'tagtype_0': 'categories',
      'tag_contains_0': 'contains',
      'tag_0': 'coffees',
      'search_simple': '1',
      'json': '1',
      'page_size': '20',
      'fields': _fields,
    });
    final http.Response res;
    try {
      res = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 15));
    } catch (e) {
      throw LookupException('Could not reach Open Food Facts. Check your connection.');
    }
    if (res.statusCode != 200) {
      throw LookupException('Open Food Facts search is busy (${res.statusCode}). Try again later.');
    }
    final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final products = (json['products'] as List?) ?? const [];
    return [
      for (final p in products.cast<Map<String, dynamic>>())
        if ((p['product_name'] as String?)?.isNotEmpty ?? false)
          parseProduct(p, barcode: p['code'] as String?),
    ];
  }

  /// Maps an Open Food Facts product to a prefilled coffee.
  static LookupResult parseProduct(Map<String, dynamic> p, {String? barcode}) {
    final categories =
        ((p['categories_tags'] as List?) ?? const []).cast<String>().toSet();
    final labels =
        ((p['labels_tags'] as List?) ?? const []).cast<String>().toSet();

    bool hasCat(List<String> needles) =>
        categories.any((c) => needles.any((n) => c.contains(n)));

    final form = hasCat(['ground-coffee', 'cafes-moulus', 'cafe-molido'])
        ? CoffeeForm.ground
        : CoffeeForm.wholeBean;
    final decaf = hasCat(['decaffeinated']) || labels.any((l) => l.contains('decaf'));

    final originText = [
      p['origins'],
      ...((p['origins_tags'] as List?) ?? const []),
    ].whereType<String>().join(' ').replaceAll('en:', '').replaceAll('-', ' ');
    final countries = detectCountries(originText);

    final brands = (p['brands'] as String?)?.split(',').first.trim();
    final name = ((p['product_name'] as String?) ?? '').trim();

    final species = labels.any((l) => l.contains('100-arabica')) ||
            categories.any((c) => c.contains('arabica'))
        ? Species.arabica
        : null;

    final grams = (p['product_quantity'] is num)
        ? (p['product_quantity'] as num).round()
        : int.tryParse('${p['product_quantity'] ?? ''}');

    return LookupResult(
      source: LookupSource.openFoodFacts,
      imageUrl: (p['image_front_url'] ?? p['image_url']) as String?,
      weightG: grams,
      coffee: Coffee(
        name: name.isEmpty ? (p['generic_name'] as String? ?? '') : name,
        roaster: brands,
        barcode: barcode,
        form: form,
        isDecaf: decaf,
        species: species,
        composition:
            countries.length > 1 ? Composition.blend : Composition.singleOrigin,
        origins: [for (final c in countries) Origin(countryCode: c)],
      ),
    );
  }
}
