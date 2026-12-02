import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../domain/equipment.dart';
import '../../domain/models.dart';
import '../common/form_scaffold.dart';
import '../common/widgets.dart';

/// "How I brew it": the coffee's recipes, grouped by equipment.
class RecipesSection extends ConsumerWidget {
  const RecipesSection({super.key, required this.detail});
  final CoffeeDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final allEquipment = ref.watch(equipmentListProvider).value ?? const <Equipment>[];
    final coffeeId = detail.coffee.id!;

    if (detail.recipes.isEmpty) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.coffee_maker_outlined),
          title: Text(allEquipment.isEmpty ? 'Add your equipment first' : 'No recipes yet'),
          subtitle: Text(allEquipment.isEmpty
              ? 'Tell the app which machines or brewers you use, then save how you brew this coffee.'
              : 'Save the equipment, drink and settings you use for this coffee.'),
          onTap: () => allEquipment.isEmpty
              ? context.push('/equipment')
              : showRecipeEditor(context, coffeeId: coffeeId),
        ),
      );
    }

    final groups = <int, List<Recipe>>{};
    for (final r in detail.recipes) {
      groups.putIfAbsent(r.equipmentId, () => []).add(r);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in groups.entries) ...[
          Builder(builder: (_) {
            final e = detail.equipment[entry.key];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 4),
              child: Row(children: [
                Icon(e?.type.icon ?? Icons.coffee_maker_outlined,
                    size: 20, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: e?.name ?? 'Equipment', style: t.titleMedium),
                    if ((e?.grinder ?? '').isNotEmpty)
                      TextSpan(text: '  ·  ${e!.grinder}', style: t.bodySmall),
                  ])),
                ),
              ]),
            );
          }),
          for (final r in entry.value)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _RecipeCard(recipe: r, equipment: detail.equipment[r.equipmentId]),
            ),
        ],
      ],
    );
  }
}

class _RecipeCard extends ConsumerWidget {
  const _RecipeCard({required this.recipe, required this.equipment});
  final Recipe recipe;
  final Equipment? equipment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final params = equipment?.params ?? const <EquipmentParam>[];
    final shown = [
      for (final p in params)
        if (recipe.values[p.key] != null && '${recipe.values[p.key]}'.isNotEmpty) p,
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/recipe/${recipe.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                if (recipe.isFavorite) ...[
                  Icon(Icons.bookmark, size: 18, color: scheme.primary),
                  const SizedBox(width: 4),
                ],
                Expanded(child: Text(recipe.title, style: t.titleMedium)),
                if (recipe.rating != null) RatingStars(rating: recipe.rating, size: 15),
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    final repo = ref.read(repositoryProvider);
                    if (v == 'edit') {
                      final result = await showRecipeEditor(context,
                          coffeeId: recipe.coffeeId, existing: recipe);
                      if (result == 'delete') await repo.deleteRecipe(recipe.id!);
                    } else if (v == 'duplicate') {
                      final copy = recipe.copy()
                        ..id = null
                        ..isFavorite = false
                        ..name = [recipe.name, 'copy'].whereType<String>().join(' ');
                      showRecipeEditor(context, coffeeId: recipe.coffeeId, existing: copy);
                    } else if (v == 'favorite') {
                      await repo.saveRecipe(recipe.copy()..isFavorite = !recipe.isFavorite);
                    } else if (v == 'delete') {
                      if (await confirmDeleteRecipe(context, recipe)) {
                        await repo.deleteRecipe(recipe.id!);
                      }
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(
                        value: 'favorite',
                        child: Text(recipe.isFavorite ? 'Remove from favourites' : 'Mark as favourite')),
                    const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ]),
              if (shown.isEmpty)
                Text('No settings saved', style: t.bodySmall)
              else
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Column(children: [
                    for (final p in shown) RecipeValueRow(param: p, value: recipe.values[p.key]),
                  ]),
                ),
              if ((recipe.notes ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8, right: 12),
                  child: Text(recipe.notes!,
                      style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One "label …… value" line of a recipe, drawn according to the setting kind.
class RecipeValueRow extends StatelessWidget {
  const RecipeValueRow({super.key, required this.param, required this.value, this.large = false});
  final EquipmentParam param;
  final Object? value;

  /// Bigger text and indicators, for the full-screen recipe page.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final valueStyle = large ? t.titleMedium : t.labelLarge;
    final labelStyle = large ? t.bodyLarge : t.bodyMedium;
    final Widget right = switch (param.kind) {
      ParamKind.level when value is num => Row(mainAxisSize: MainAxisSize.min, children: [
          LevelIcons(
              value: (value as num).round(),
              max: param.effectiveMax.round(),
              icon: Icons.circle,
              size: large ? 18 : 14),
          const SizedBox(width: 8),
          Text(param.format(value), style: valueStyle),
        ]),
      ParamKind.grind when value is num => Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: large ? 120 : 90,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                minHeight: 8,
                value: param.effectiveMax == param.effectiveMin
                    ? 1
                    : (((value as num) - param.effectiveMin) /
                            (param.effectiveMax - param.effectiveMin))
                        .clamp(0, 1)
                        .toDouble(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text('${param.format(value)} / ${param.effectiveMin}–${param.effectiveMax}',
              style: valueStyle),
        ]),
      _ => Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: Text(param.format(value),
                textAlign: TextAlign.right, style: valueStyle),
          ),
        ),
    };
    return Padding(
      padding: EdgeInsets.only(top: large ? 14 : 8),
      child: Row(children: [
        Expanded(child: Text(param.label, style: labelStyle)),
        right,
      ]),
    );
  }
}

/// Same confirmation everywhere a recipe can be deleted.
Future<bool> confirmDeleteRecipe(BuildContext context, Recipe recipe) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Delete recipe?'),
      content: Text('"${recipe.title}" will be permanently deleted. This cannot be undone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
      ],
    ),
  );
  return ok == true;
}

// ------------------------------------------------------------------ editor

/// Opens the recipe form full screen. Completes with 'delete' when the user
/// confirmed deleting the recipe: the caller deletes it (after leaving any
/// page that shows it, so nothing flashes "not found").
Future<String?> showRecipeEditor(BuildContext context,
    {required int coffeeId, Recipe? existing}) {
  return pushFormPage<String>(
      context, (_) => RecipeEditor(coffeeId: coffeeId, existing: existing));
}

class RecipeEditor extends ConsumerStatefulWidget {
  const RecipeEditor({super.key, required this.coffeeId, this.existing});
  final int coffeeId;
  final Recipe? existing;

  @override
  ConsumerState<RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends ConsumerState<RecipeEditor> {
  static const _otherDrink = '\u0000other';

  Recipe? _r;
  final _name = TextEditingController();
  final _notes = TextEditingController();
  final _customDrink = TextEditingController();
  final Map<String, TextEditingController> _fields = {};
  String? _drinkChoice;
  String? _error;
  String? _initial;

  /// Everything the user can change, to detect unsaved edits.
  String _snapshot() {
    final r = _r;
    if (r == null) return '';
    final fields = {for (final e in _fields.entries) e.key: e.value.text};
    return jsonEncode([
      r.equipmentId, _drinkChoice, _customDrink.text, _name.text, _notes.text,
      r.values, r.rating, r.isFavorite, fields,
    ]);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete recipe?'),
        content: const Text('This recipe will be permanently deleted. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Navigator.pop(context, 'delete');
  }

  @override
  void dispose() {
    for (final c in [_name, _notes, _customDrink, ..._fields.values]) {
      c.dispose();
    }
    super.dispose();
  }

  void _init(List<Equipment> equipment) {
    if (_r != null || equipment.isEmpty) return;
    final r = widget.existing?.copy() ??
        Recipe(coffeeId: widget.coffeeId, equipmentId: equipment.first.id!, drink: '');
    _r = r;
    _name.text = r.name ?? '';
    _notes.text = r.notes ?? '';
    _setDrinkFrom(equipment.firstWhere((e) => e.id == r.equipmentId,
        orElse: () => equipment.first));
    // Create the text fields up front so the snapshot covers them.
    for (final p in equipment
        .firstWhere((e) => e.id == r.equipmentId, orElse: () => equipment.first)
        .params) {
      if (p.kind == ParamKind.number || p.kind == ParamKind.text) _field(p);
    }
    _initial = _snapshot();
  }

  void _setDrinkFrom(Equipment e) {
    final r = _r!;
    if (r.drink.isEmpty) {
      _drinkChoice = e.drinks.isNotEmpty ? e.drinks.first : _otherDrink;
    } else if (e.drinks.contains(r.drink)) {
      _drinkChoice = r.drink;
    } else {
      _drinkChoice = _otherDrink;
      _customDrink.text = r.drink;
    }
  }

  TextEditingController _field(EquipmentParam p) => _fields.putIfAbsent(p.key, () {
        final v = _r!.values[p.key];
        final text = switch (v) {
          null => '',
          num n when n == n.roundToDouble() => '${n.round()}',
          _ => '$v',
        };
        return TextEditingController(text: text);
      });

  Future<void> _save(Equipment e) async {
    final r = _r!;
    final drink = _drinkChoice == _otherDrink ? _customDrink.text.trim() : (_drinkChoice ?? '');
    if (drink.isEmpty) {
      setState(() => _error = 'Choose or type a drink');
      return;
    }
    for (final p in e.params) {
      if (p.kind == ParamKind.number || p.kind == ParamKind.text) {
        final raw = _field(p).text.trim();
        if (raw.isEmpty) {
          r.values.remove(p.key);
        } else if (p.kind == ParamKind.number) {
          final n = num.tryParse(raw.replaceAll(',', '.'));
          if (n == null) {
            setState(() => _error = '${p.label} must be a number');
            return;
          }
          r.values[p.key] = n;
        } else {
          r.values[p.key] = raw;
        }
      }
    }
    r
      ..drink = drink
      ..name = _name.text.trim().isEmpty ? null : _name.text.trim()
      ..notes = _notes.text.trim().isEmpty ? null : _notes.text.trim();
    await ref.read(repositoryProvider).saveRecipe(r);
    if (mounted) Navigator.pop(context);
  }

  Widget _input(EquipmentParam p) {
    final r = _r!;
    final t = Theme.of(context).textTheme;
    final value = r.values[p.key];
    Widget labelled(Widget child, {Widget? trailing}) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(p.label, style: t.titleSmall)),
              ?trailing,
            ]),
            const SizedBox(height: 6),
            child,
          ]),
        );
    Widget clear() => value == null
        ? const SizedBox.shrink()
        : TextButton(
            onPressed: () => setState(() => r.values.remove(p.key)),
            child: const Text('Clear'));

    switch (p.kind) {
      case ParamKind.level:
        final max = p.effectiveMax.round().clamp(1, 20);
        if (max <= 6) {
          return labelled(
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                emptySelectionAllowed: true,
                segments: [
                  for (var i = 1; i <= max; i++) ButtonSegment(value: i, label: Text('$i')),
                ],
                selected: {if (value is num) value.round()},
                onSelectionChanged: (s) => setState(() =>
                    s.isEmpty ? r.values.remove(p.key) : r.values[p.key] = s.first),
              ),
            ),
            trailing: clear(),
          );
        }
        continue slider;
      slider:
      case ParamKind.grind:
        final min = p.effectiveMin.toDouble();
        final max = p.effectiveMax.toDouble();
        // Grind dials can have half or tenth steps (max one decimal).
        final step = p.kind == ParamKind.grind ? (p.step ?? 1).toDouble() : 1.0;
        num snap(double x) {
          final s = ((x - min) / step).round() * step + min;
          final rounded = double.parse(s.clamp(min, max).toStringAsFixed(1));
          return rounded == rounded.roundToDouble() ? rounded.round() : rounded;
        }

        final v = value is num ? value.toDouble().clamp(min, max) : null;
        void set(double x) => setState(() => r.values[p.key] = snap(x));
        return labelled(
          Row(children: [
            IconButton(
              tooltip: 'Lower ${p.label.toLowerCase()}',
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: () => set((v ?? min) - step),
            ),
            Expanded(
              child: Slider(
                value: v ?? min,
                min: min,
                max: max,
                divisions: ((max - min) / step).round().clamp(1, 400),
                label: v == null ? 'Not set' : p.format(v),
                onChanged: set,
              ),
            ),
            IconButton(
              tooltip: 'Raise ${p.label.toLowerCase()}',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => set((v ?? min) + step),
            ),
            SizedBox(
              width: 52,
              child: Text(v == null ? '–' : p.format(v),
                  textAlign: TextAlign.right, style: t.titleMedium),
            ),
          ]),
          trailing: clear(),
        );
      case ParamKind.number:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: _field(p),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: p.label, suffixText: p.unit),
          ),
        );
      case ParamKind.text:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: _field(p),
            decoration: InputDecoration(labelText: p.label),
          ),
        );
      case ParamKind.choice:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: p.options.contains(value) ? value as String : null,
            decoration: InputDecoration(labelText: p.label),
            items: [
              for (final o in p.options) DropdownMenuItem(value: o, child: Text(o)),
            ],
            onChanged: (o) => setState(() => o == null ? r.values.remove(p.key) : r.values[p.key] = o),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final equipment = ref.watch(equipmentListProvider).value;
    if (equipment == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (equipment.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Cancel',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text('New recipe'),
        ),
        body: EmptyState(
          icon: Icons.coffee_maker_outlined,
          title: 'Add your equipment first',
          message: 'Recipes are saved for a machine or brewer.',
          action: FilledButton(
            onPressed: () {
              final router = GoRouter.of(context);
              Navigator.pop(context);
              router.push('/equipment');
            },
            child: const Text('Go to My equipment'),
          ),
        ),
      );
    }
    _init(equipment);
    final r = _r!;
    final e = equipment.firstWhere((x) => x.id == r.equipmentId, orElse: () => equipment.first);
    r.equipmentId = e.id!;
    final t = Theme.of(context).textTheme;
    const gap = SizedBox(height: 12);

    return FormScaffold(
      title: r.id == null ? 'New recipe' : 'Edit recipe',
      onSave: () => _save(e),
      isDirty: () => _snapshot() != _initial,
      body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: [
            DropdownButtonFormField<int>(
              initialValue: e.id,
              decoration: const InputDecoration(labelText: 'Equipment'),
              items: [
                for (final x in equipment)
                  DropdownMenuItem(
                    value: x.id,
                    child: Row(children: [
                      Icon(x.type.icon, size: 18),
                      const SizedBox(width: 8),
                      Text(x.name),
                    ]),
                  ),
              ],
              onChanged: (id) => setState(() {
                if (id == null || id == r.equipmentId) return;
                r
                  ..equipmentId = id
                  ..values = {};
                for (final c in _fields.values) {
                  c.dispose();
                }
                _fields.clear();
                _setDrinkFrom(equipment.firstWhere((x) => x.id == id));
              }),
            ),
            gap,
            DropdownButtonFormField<String>(
              key: ValueKey('drink-${e.id}'),
              initialValue: _drinkChoice,
              decoration: const InputDecoration(labelText: 'Drink'),
              items: [
                for (final d in e.drinks) DropdownMenuItem(value: d, child: Text(d)),
                const DropdownMenuItem(value: _otherDrink, child: Text('Other…')),
              ],
              onChanged: (d) => setState(() => _drinkChoice = d),
            ),
            if (_drinkChoice == _otherDrink) ...[
              gap,
              TextField(
                controller: _customDrink,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Drink name'),
              ),
            ],
            gap,
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  labelText: 'Variant name (optional)', hintText: 'e.g. Short, With oat milk'),
            ),
            SectionLabel('${e.name} settings'),
            if (e.params.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text('This equipment has no settings yet. Add them in My equipment.',
                    style: t.bodyMedium),
              ),
            for (final p in e.params) _input(p),
            TextField(
              controller: _notes,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
            gap,
            Text('How good is it this way?', style: t.titleSmall),
            RatingInput(value: r.rating, onChanged: (v) => setState(() => r.rating = v)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Favourite recipe'),
              subtitle: const Text('Shown on the coffee in your library'),
              value: r.isFavorite,
              onChanged: (v) => setState(() => r.isFavorite = v),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            if (r.id != null) DeleteButton(label: 'Delete recipe', onPressed: _delete),
          ],
      ),
    );
  }
}
