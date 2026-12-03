import 'package:flutter/material.dart';

/// Top-level categories of the SCA / WCR Coffee Taster's Flavor Wheel,
/// with common descriptors used by specialty roasters.
enum FlavorCategory {
  fruity('Fruity', Color(0xFFD9534F), [
    'Berry',
    'Blackberry',
    'Raspberry',
    'Blueberry',
    'Strawberry',
    'Red fruits',
    'Cherry',
    'Blackcurrant',
    'Citrus',
    'Lemon',
    'Orange',
    'Grapefruit',
    'Lime',
    'Apple',
    'Pear',
    'Peach',
    'Apricot',
    'Plum',
    'Grape',
    'Pineapple',
    'Mango',
    'Passion fruit',
    'Tropical fruit',
    'Bergamot',
    'Raisin',
    'Prune',
    'Dried fig',
    'Date',
  ]),
  floral('Floral', Color(0xFFC77DBA), [
    'Jasmine',
    'Rose',
    'Chamomile',
    'Orange blossom',
    'Lavender',
    'Hibiscus',
    'Black tea',
    'Earl grey',
  ]),
  sweet('Sweet', Color(0xFFE0A030), [
    'Caramel',
    'Brown sugar',
    'Cane sugar',
    'Panela',
    'Honey',
    'Maple syrup',
    'Molasses',
    'Vanilla',
    'Toffee',
    'Butterscotch',
    'Candy',
  ]),
  nuttyCocoa('Nutty / Cocoa', Color(0xFF8D5B3E), [
    'Chocolate',
    'Dark chocolate',
    'Milk chocolate',
    'Cocoa',
    'Hazelnut',
    'Almond',
    'Peanut',
    'Walnut',
    'Praline',
    'Nougat',
  ]),
  spices('Spices', Color(0xFFB5652A), [
    'Cinnamon',
    'Clove',
    'Nutmeg',
    'Cardamom',
    'Anise',
    'Black pepper',
    'Ginger',
  ]),
  roasted('Roasted', Color(0xFF5A4636), [
    'Toasted',
    'Malt',
    'Cereal',
    'Smoky',
    'Tobacco',
    'Pipe tobacco',
    'Burnt',
    'Biscuit',
    'Bread',
  ]),
  sourFermented('Sour / Fermented', Color(0xFF9C6FB5), [
    'Winey',
    'Whiskey',
    'Rum',
    'Fermented',
    'Overripe',
    'Kombucha',
    'Yogurt',
    'Acetic',
  ]),
  greenVegetative('Green / Vegetative', Color(0xFF5E9B5A), [
    'Herbal',
    'Grassy',
    'Green tea',
    'Pea',
    'Olive oil',
    'Fresh',
    'Mint',
  ]),
  other('Other', Color(0xFF7A8A99), [
    'Earthy',
    'Woody',
    'Cedar',
    'Leather',
    'Mineral',
    'Salty',
    'Papery',
    'Musty',
  ]);

  const FlavorCategory(this.label, this.color, this.descriptors);
  final String label;
  final Color color;
  final List<String> descriptors;
}

final Map<String, FlavorCategory> _categoryByTag = {
  for (final c in FlavorCategory.values)
    for (final d in c.descriptors) d.toLowerCase(): c,
};

/// Category for a tag, or null for custom tags.
FlavorCategory? categoryOfTag(String tag) =>
    _categoryByTag[tag.trim().toLowerCase()];
