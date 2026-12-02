import '../../domain/models.dart';

enum LookupSource {
  library('My library'),
  openFoodFacts('Open Food Facts'),
  coffeeDb('coffeeDB'),

  /// Typed by the user (only a barcode or name carried over).
  manual('Manual');

  const LookupSource(this.label);
  final String label;
}

/// A candidate coffee found in a public database, used to prefill the form.
class LookupResult {
  LookupResult({
    required this.coffee,
    required this.source,
    this.imageUrl,
    this.weightG,
  });

  /// Prefilled (unsaved) coffee.
  final Coffee coffee;
  final LookupSource source;
  final String? imageUrl;

  /// Bag weight if the source knows it (prefills the first purchase).
  final int? weightG;
}

class LookupException implements Exception {
  LookupException(this.message);
  final String message;
  @override
  String toString() => message;
}
