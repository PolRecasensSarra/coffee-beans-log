import 'dart:convert';

import 'package:flutter/material.dart';

/// Kind of equipment. Each type comes with a template of typical
/// parameters and drinks that the user can then change freely.
enum EquipmentType {
  superAutomatic('Super-automatic', Icons.coffee_maker),
  espressoMachine('Espresso machine', Icons.coffee),
  pourOver('Pour-over / filter', Icons.filter_alt_outlined),
  immersion('Immersion (French press, AeroPress…)', Icons.local_drink_outlined),
  moka('Moka pot', Icons.emoji_food_beverage_outlined),
  other('Other', Icons.handyman_outlined);

  const EquipmentType(this.label, this.icon);
  final String label;
  final IconData icon;

  /// Whether a separate grinder is usually involved.
  bool get usesExternalGrinder => this != EquipmentType.superAutomatic;
}

enum ParamKind {
  level('Level (1 to N)'),
  number('Number with unit'),
  grind('Grind setting'),
  text('Text'),
  choice('List of options');

  const ParamKind(this.label);
  final String label;
}

/// One configurable setting of a piece of equipment (e.g. "Temperature",
/// level 1–3, or "Dose", number in g).
class EquipmentParam {
  EquipmentParam({
    required this.key,
    required this.label,
    required this.kind,
    this.min,
    this.max,
    this.step,
    this.unit,
    List<String>? options,
  }) : options = options ?? [];

  /// Stable id used as the key of recipe values. Never changes when the
  /// label is renamed.
  final String key;
  String label;
  ParamKind kind;
  num? min;
  num? max;
  num? step;
  String? unit;
  List<String> options;

  num get effectiveMin => min ?? 1;
  num get effectiveMax => max ?? (kind == ParamKind.level ? 3 : 10);

  /// Formats a stored value for display, e.g. "2/3", "18 g", "Grind 4".
  String format(Object? value) {
    if (value == null || (value is String && value.isEmpty)) return '–';
    switch (kind) {
      case ParamKind.level:
        return '$value/${_n(effectiveMax)}';
      case ParamKind.number:
        final v = value is num ? _n(value) : '$value';
        return unit == null || unit!.isEmpty ? v : '$v $unit';
      case ParamKind.grind:
        return value is num ? _n(value) : '$value';
      case ParamKind.text:
      case ParamKind.choice:
        return '$value';
    }
  }

  static String _n(num v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toString();

  Map<String, Object?> toJson() => {
        'key': key,
        'label': label,
        'kind': kind.name,
        if (min != null) 'min': min,
        if (max != null) 'max': max,
        if (step != null) 'step': step,
        if (unit != null) 'unit': unit,
        if (options.isNotEmpty) 'options': options,
      };

  factory EquipmentParam.fromJson(Map<String, dynamic> j) => EquipmentParam(
        key: j['key'] as String,
        label: j['label'] as String? ?? '',
        kind: ParamKind.values.firstWhere((k) => k.name == j['kind'],
            orElse: () => ParamKind.text),
        min: j['min'] as num?,
        max: j['max'] as num?,
        step: j['step'] as num?,
        unit: j['unit'] as String?,
        options: ((j['options'] as List?) ?? const []).map((e) => '$e').toList(),
      );

  EquipmentParam copy() => EquipmentParam.fromJson(toJson());
}

/// A machine or brewer the user owns (e.g. "Magnifica Start", "V60").
class Equipment {
  Equipment({
    this.id,
    required this.name,
    required this.type,
    this.grinder,
    this.notes,
    List<EquipmentParam>? params,
    List<String>? drinks,
    this.position = 0,
  })  : params = params ?? [],
        drinks = drinks ?? [];

  int? id;
  String name;
  EquipmentType type;

  /// Grinder used with it (for equipment without a built-in grinder).
  String? grinder;
  String? notes;
  List<EquipmentParam> params;
  List<String> drinks;
  int position;

  EquipmentParam? param(String key) {
    for (final p in params) {
      if (p.key == key) return p;
    }
    return null;
  }

  Map<String, Object?> toRow() => {
        if (id != null) 'id': id,
        'name': name.trim(),
        'type': type.name,
        'grinder': grinder,
        'notes': notes,
        'params_json': jsonEncode(params.map((p) => p.toJson()).toList()),
        'drinks_json': jsonEncode(drinks),
        'position': position,
      };

  factory Equipment.fromRow(Map<String, Object?> r) => Equipment(
        id: (r['id'] as num?)?.toInt(),
        name: r['name'] as String? ?? '',
        type: EquipmentType.values.firstWhere((t) => t.name == r['type'],
            orElse: () => EquipmentType.other),
        grinder: r['grinder'] as String?,
        notes: r['notes'] as String?,
        params: [
          for (final p in (jsonDecode(r['params_json'] as String? ?? '[]') as List))
            EquipmentParam.fromJson(Map<String, dynamic>.from(p as Map)),
        ],
        drinks: ((jsonDecode(r['drinks_json'] as String? ?? '[]') as List))
            .map((e) => '$e')
            .toList(),
        position: (r['position'] as num?)?.toInt() ?? 0,
      );

  Equipment copy() => Equipment.fromRow(toRow());

  /// A new, unsaved piece of equipment prefilled from its type's template.
  factory Equipment.fromTemplate(EquipmentType type, {String? name}) {
    final t = templateFor(type);
    return Equipment(
      name: name ?? '',
      type: type,
      params: [for (final p in t.params) p.copy()],
      drinks: [...t.drinks],
    );
  }
}

/// How the user prepares a given coffee with a given equipment and drink.
class Recipe {
  Recipe({
    this.id,
    required this.coffeeId,
    required this.equipmentId,
    required this.drink,
    this.name,
    Map<String, Object?>? values,
    this.notes,
    this.rating,
    this.isFavorite = false,
    DateTime? updatedAt,
  })  : values = values ?? {},
        updatedAt = updatedAt ?? DateTime.now();

  int? id;
  int coffeeId;
  int equipmentId;
  String drink;

  /// Optional variant name, e.g. "Short" for a second espresso recipe.
  String? name;

  /// Parameter values keyed by [EquipmentParam.key].
  Map<String, Object?> values;
  String? notes;
  double? rating;
  bool isFavorite;
  DateTime updatedAt;

  String get title =>
      (name == null || name!.trim().isEmpty) ? drink : '$drink · ${name!.trim()}';

  Map<String, Object?> toRow() => {
        if (id != null) 'id': id,
        'coffee_id': coffeeId,
        'equipment_id': equipmentId,
        'drink': drink,
        'name': name,
        'values_json': jsonEncode(values),
        'notes': notes,
        'rating': rating,
        'is_favorite': isFavorite ? 1 : 0,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory Recipe.fromRow(Map<String, Object?> r) => Recipe(
        id: (r['id'] as num?)?.toInt(),
        coffeeId: (r['coffee_id'] as num).toInt(),
        equipmentId: (r['equipment_id'] as num).toInt(),
        drink: r['drink'] as String? ?? '',
        name: r['name'] as String?,
        values: Map<String, Object?>.from(
            jsonDecode(r['values_json'] as String? ?? '{}') as Map),
        notes: r['notes'] as String?,
        rating: (r['rating'] as num?)?.toDouble(),
        isFavorite: r['is_favorite'] == 1,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
            (r['updated_at'] as num?)?.toInt() ?? 0),
      );

  Recipe copy() => Recipe.fromRow(toRow());
}

// ------------------------------------------------------------------ templates

class EquipmentTemplate {
  const EquipmentTemplate(this.params, this.drinks);
  final List<EquipmentParam> params;
  final List<String> drinks;
}

EquipmentParam _level(String key, String label, int max) =>
    EquipmentParam(key: key, label: label, kind: ParamKind.level, min: 1, max: max);
EquipmentParam _number(String key, String label, String unit, {num step = 1}) =>
    EquipmentParam(key: key, label: label, kind: ParamKind.number, unit: unit, step: step);
EquipmentParam _grind(int min, int max) =>
    EquipmentParam(key: 'grind', label: 'Grind', kind: ParamKind.grind, min: min, max: max, step: 1);

EquipmentTemplate templateFor(EquipmentType type) => switch (type) {
      EquipmentType.superAutomatic => EquipmentTemplate([
          _level('temperature', 'Temperature', 3),
          _level('strength', 'Coffee strength', 3),
          _grind(1, 13),
          _number('volume', 'Volume', 'ml'),
        ], ['Espresso', 'Lungo', 'Americano', 'With milk']),
      EquipmentType.espressoMachine => EquipmentTemplate([
          _number('dose', 'Dose', 'g', step: 0.1),
          _number('yield', 'Yield', 'g', step: 0.1),
          _number('time', 'Time', 's'),
          _number('water_temp', 'Water temperature', '°C'),
          _grind(0, 40),
        ], ['Espresso', 'Ristretto', 'Lungo']),
      EquipmentType.pourOver => EquipmentTemplate([
          _number('dose', 'Dose', 'g', step: 0.1),
          _number('water', 'Water', 'g'),
          _number('water_temp', 'Water temperature', '°C'),
          _grind(0, 40),
          _number('bloom', 'Bloom', 's'),
          _number('total_time', 'Total time', 's'),
        ], ['Filter']),
      EquipmentType.immersion => EquipmentTemplate([
          _number('dose', 'Dose', 'g', step: 0.1),
          _number('water', 'Water', 'g'),
          _number('water_temp', 'Water temperature', '°C'),
          _grind(0, 40),
          _number('steep_time', 'Steep time', 's'),
        ], ['Regular', 'Concentrate']),
      EquipmentType.moka => EquipmentTemplate([
          _number('dose', 'Dose', 'g', step: 0.1),
          _grind(0, 40),
          _level('heat', 'Heat', 5),
        ], ['Moka']),
      EquipmentType.other => const EquipmentTemplate([], []),
    };

/// The user's original machine, recreated when migrating old data.
Equipment magnificaStartPreset({int grindMax = 13}) => Equipment(
      name: 'Magnifica Start',
      type: EquipmentType.superAutomatic,
      params: [
        _level('temperature', 'Temperature', 3),
        _level('strength', 'Coffee amount', 3),
        _grind(1, grindMax),
        _number('volume', 'Volume', 'ml'),
      ],
      drinks: ['Espresso', 'Coffee with milk', 'Long', 'Filter style', 'Americano'],
    );

/// New stable key for a user-created parameter.
String newParamKey() => 'p${DateTime.now().microsecondsSinceEpoch}';
