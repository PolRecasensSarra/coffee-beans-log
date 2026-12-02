import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../common/widgets.dart';

IconData drinkIcon(DrinkType d) => switch (d) {
      DrinkType.espresso => Icons.coffee,
      DrinkType.coffeeWithMilk => Icons.local_cafe,
      DrinkType.long => Icons.coffee_outlined,
      DrinkType.filterStyle => Icons.filter_alt_outlined,
      DrinkType.americano => Icons.emoji_food_beverage_outlined,
    };

/// Per-drink De'Longhi Magnifica Start settings for one coffee.
class BrewSettingsSection extends ConsumerStatefulWidget {
  const BrewSettingsSection({super.key, required this.coffee, required this.brews});
  final Coffee coffee;
  final Map<DrinkType, BrewSetting> brews;

  @override
  ConsumerState<BrewSettingsSection> createState() => _BrewSettingsSectionState();
}

class _BrewSettingsSectionState extends ConsumerState<BrewSettingsSection> {
  DrinkType _drink = DrinkType.espresso;

  @override
  Widget build(BuildContext context) {
    final grindMax = ref.watch(settingsProvider.select((s) => s.grindMax));
    final setting = widget.brews[_drink];
    final t = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final d in DrinkType.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(drinkIcon(d), size: 18),
                    label: Text(d.label),
                    selected: d == _drink,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _drink = d),
                    side: widget.brews.containsKey(d)
                        ? BorderSide(color: Theme.of(context).colorScheme.primary)
                        : null,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: setting == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('No ${_drink.label.toLowerCase()} settings yet', style: t.titleMedium),
                      const SizedBox(height: 4),
                      Text('Save the temperature, coffee amount and grind you use.',
                          style: t.bodyMedium),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => showBrewEditor(context, ref,
                                coffeeId: widget.coffee.id!, drink: _drink, grindMax: grindMax),
                            icon: const Icon(Icons.tune),
                            label: const Text('Set up'),
                          ),
                          if (_drink != DrinkType.espresso &&
                              widget.brews[DrinkType.espresso] != null)
                            OutlinedButton.icon(
                              onPressed: () => showBrewEditor(context, ref,
                                  coffeeId: widget.coffee.id!,
                                  drink: _drink,
                                  grindMax: grindMax,
                                  template: widget.brews[DrinkType.espresso]),
                              icon: const Icon(Icons.copy, size: 18),
                              label: const Text('Copy espresso'),
                            ),
                        ],
                      ),
                    ],
                  )
                : _BrewView(
                    setting: setting,
                    grindMax: grindMax,
                    onEdit: () => showBrewEditor(context, ref,
                        coffeeId: widget.coffee.id!,
                        drink: _drink,
                        grindMax: grindMax,
                        existing: setting),
                  ),
          ),
        ),
      ],
    );
  }
}

class _BrewView extends StatelessWidget {
  const _BrewView({required this.setting, required this.grindMax, required this.onEdit});
  final BrewSetting setting;
  final int grindMax;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget row(String label, Widget value) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            children: [
              SizedBox(width: 120, child: Text(label, style: t.bodyMedium)),
              Expanded(child: Align(alignment: Alignment.centerLeft, child: value)),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(drinkIcon(setting.drinkType)),
            const SizedBox(width: 8),
            Expanded(child: Text(setting.drinkType.label, style: t.titleMedium)),
            if (setting.rating != null) RatingStars(rating: setting.rating, size: 16),
            IconButton(tooltip: 'Edit settings', onPressed: onEdit, icon: const Icon(Icons.edit_outlined)),
          ],
        ),
        const SizedBox(height: 8),
        row(
          'Temperature',
          Row(mainAxisSize: MainAxisSize.min, children: [
            LevelIcons(
                value: setting.temperature,
                max: MachineLimits.temperatureMax,
                icon: Icons.thermostat),
            const SizedBox(width: 8),
            Text('${setting.temperature}/${MachineLimits.temperatureMax}', style: t.labelLarge),
          ]),
        ),
        row(
          'Coffee amount',
          Row(mainAxisSize: MainAxisSize.min, children: [
            LevelIcons(
                value: setting.coffeeAmount,
                max: MachineLimits.coffeeAmountMax,
                icon: Icons.coffee),
            const SizedBox(width: 8),
            Text('${setting.coffeeAmount}/${MachineLimits.coffeeAmountMax}', style: t.labelLarge),
          ]),
        ),
        row(
          'Grind level',
          Row(children: [
            Expanded(
              child: PillScale(value: setting.grindLevel, max: grindMax),
            ),
            const SizedBox(width: 8),
            Text('${setting.grindLevel}', style: t.titleMedium),
          ]),
        ),
        Text('1 = finest · $grindMax = coarsest', style: t.bodySmall),
        if (setting.volumeMl != null) ...[
          const SizedBox(height: 12),
          row('Volume', Text('${setting.volumeMl} ml', style: t.labelLarge)),
        ],
        if ((setting.notes ?? '').isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(setting.notes!, style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
        ],
      ],
    );
  }
}

Future<void> showBrewEditor(
  BuildContext context,
  WidgetRef ref, {
  required int coffeeId,
  required DrinkType drink,
  required int grindMax,
  BrewSetting? existing,
  BrewSetting? template,
}) {
  final base = existing ?? template;
  final s = BrewSetting(
    coffeeId: coffeeId,
    drinkType: drink,
    temperature: base?.temperature ?? 2,
    coffeeAmount: base?.coffeeAmount ?? 2,
    grindLevel: (base?.grindLevel ?? (grindMax / 2).ceil()).clamp(1, grindMax),
    volumeMl: base?.volumeMl,
    notes: existing?.notes,
    rating: existing?.rating,
  );
  final volume = TextEditingController(text: s.volumeMl?.toString() ?? '');
  final notes = TextEditingController(text: s.notes ?? '');

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setState) {
        final t = Theme.of(sheet).textTheme;
        Widget stepper(String title, String hint, int value, int max, IconData icon,
                ValueChanged<int> onChanged) =>
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.titleSmall),
                  Text(hint, style: t.bodySmall),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      for (var i = 1; i <= max; i++)
                        ButtonSegment(
                          value: i,
                          label: Text('$i'),
                          icon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [for (var j = 0; j < i; j++) Icon(icon, size: 14)],
                          ),
                        ),
                    ],
                    selected: {value},
                    onSelectionChanged: (v) => setState(() => onChanged(v.first)),
                  ),
                ],
              ),
            );

        return Padding(
          padding: EdgeInsets.fromLTRB(
              20, 0, 20, 20 + MediaQuery.of(sheet).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Icon(drinkIcon(drink)),
                  const SizedBox(width: 8),
                  Text(drink.label, style: t.titleLarge),
                ]),
                const SizedBox(height: 16),
                stepper('Temperature', 'Low · Medium · High', s.temperature,
                    MachineLimits.temperatureMax, Icons.thermostat,
                    (v) => s.temperature = v),
                stepper('Coffee amount', 'Mild · Normal · Strong', s.coffeeAmount,
                    MachineLimits.coffeeAmountMax, Icons.coffee,
                    (v) => s.coffeeAmount = v),
                Row(children: [
                  Expanded(child: Text('Grind level', style: t.titleSmall)),
                  Text('${s.grindLevel}', style: t.titleLarge),
                ]),
                Text('1 = finest · $grindMax = coarsest', style: t.bodySmall),
                Slider(
                  value: s.grindLevel.toDouble(),
                  min: 1,
                  max: grindMax.toDouble(),
                  divisions: grindMax - 1,
                  label: '${s.grindLevel}',
                  onChanged: (v) => setState(() => s.grindLevel = v.round()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: volume,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Volume (ml, optional)', suffixText: 'ml'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notes,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'Notes (e.g. milk amount, double shot…)'),
                ),
                const SizedBox(height: 12),
                Text('How good is it with these settings?', style: t.titleSmall),
                RatingInput(value: s.rating, onChanged: (v) => setState(() => s.rating = v)),
                const SizedBox(height: 20),
                Row(
                  children: [
                    if (existing != null)
                      TextButton(
                        onPressed: () async {
                          await ref.read(repositoryProvider).deleteBrew(coffeeId, drink);
                          if (sheet.mounted) Navigator.pop(sheet);
                        },
                        child: const Text('Remove'),
                      ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () async {
                        s.volumeMl = int.tryParse(volume.text.trim());
                        s.notes = notes.text.trim().isEmpty ? null : notes.text.trim();
                        await ref.read(repositoryProvider).saveBrew(s);
                        if (sheet.mounted) Navigator.pop(sheet);
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
