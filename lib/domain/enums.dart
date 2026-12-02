/// Enumerations shared across the app. Each value has a stable [name]
/// (persisted in the database) and a human readable [label].
library;

T enumByName<T extends Enum>(List<T> values, String? name, T fallback) {
  if (name == null) return fallback;
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

enum CoffeeForm {
  wholeBean('Whole bean'),
  ground('Ground');

  const CoffeeForm(this.label);
  final String label;
}

enum RoastLevel {
  light('Light'),
  mediumLight('Medium-light'),
  medium('Medium'),
  mediumDark('Medium-dark'),
  dark('Dark');

  const RoastLevel(this.label);
  final String label;
}

enum ProcessMethod {
  washed('Washed'),
  natural('Natural'),
  honey('Honey'),
  anaerobic('Anaerobic'),
  carbonicMaceration('Carbonic maceration'),
  wetHulled('Wet-hulled'),
  experimental('Experimental'),
  other('Other');

  const ProcessMethod(this.label);
  final String label;
}

enum Species {
  arabica('100% Arabica'),
  robusta('100% Robusta'),
  arabicaRobusta('Arabica / Robusta'),
  other('Other');

  const Species(this.label);
  final String label;
}

enum Composition {
  singleOrigin('Single origin'),
  blend('Blend');

  const Composition(this.label);
  final String label;
}

/// What a coffee is recommended for (as roasters label it).
enum BrewTarget {
  espresso('Espresso'),
  filter('Filter'),
  milk('With milk'),
  omni('Omni');

  const BrewTarget(this.label);
  final String label;
}

/// Drinks the De'Longhi Magnifica Start can make.
enum DrinkType {
  espresso('Espresso'),
  coffeeWithMilk('Coffee with milk'),
  long('Long'),
  filterStyle('Filter style'),
  americano('Americano');

  const DrinkType(this.label);
  final String label;
}

enum SortOption {
  recent('Recently added'),
  rating('My rating'),
  scaScore('SCA score'),
  name('Name'),
  lastPurchase('Last purchase');

  const SortOption(this.label);
  final String label;
}

/// Machine limits for the De'Longhi Magnifica Start.
class MachineLimits {
  static const int temperatureMax = 3;
  static const int coffeeAmountMax = 3;
  static const int defaultGrindMax = 13;
}
