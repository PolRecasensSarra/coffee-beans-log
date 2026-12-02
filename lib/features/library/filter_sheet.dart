import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../domain/coffee_filter.dart';
import '../../domain/countries.dart';
import '../../domain/enums.dart';
import '../../domain/flavor_wheel.dart';
import '../common/widgets.dart';

void showFilterSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const FilterSheet(),
  );
}

class FilterSheet extends ConsumerStatefulWidget {
  const FilterSheet({super.key});

  @override
  ConsumerState<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<FilterSheet> {
  late CoffeeFilter f = ref.read(filterProvider);

  Set<T> _toggle<T>(Set<T> set, T v, bool on) =>
      on ? {...set, v} : ({...set}..remove(v));

  Widget _chips<T>(Iterable<T> values, Set<T> selected, String Function(T) label,
      void Function(Set<T>) onChange) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final v in values)
          FilterChip(
            label: Text(label(v)),
            selected: selected.contains(v),
            onSelected: (on) => onChange(_toggle(selected, v, on)),
          ),
      ],
    );
  }

  Widget _triState(String title, bool? value, ValueChanged<bool?> onChanged,
      {String yes = 'Yes', String no = 'No'}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(child: Text(title)),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              const ButtonSegment(value: 0, label: Text('Any')),
              ButtonSegment(value: 1, label: Text(yes)),
              ButtonSegment(value: 2, label: Text(no)),
            ],
            selected: {value == null ? 0 : (value ? 1 : 2)},
            onSelectionChanged: (s) =>
                onChanged(s.first == 0 ? null : s.first == 1),
          ),
        ],
      ),
    );
  }

  Widget _range(String title, NumRange<int> r, ValueChanged<NumRange<int>> onChanged,
      {List<String> ends = const ['Low', 'High']}) {
    final values = RangeValues((r.min ?? 1).toDouble(), (r.max ?? 5).toDouble());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(title)),
            Text(r.isOpen ? 'Any' : '${values.start.round()} – ${values.end.round()}',
                style: Theme.of(context).textTheme.labelLarge),
          ],
        ),
        RangeSlider(
          values: values,
          min: 1,
          max: 5,
          divisions: 4,
          labels: RangeLabels('${values.start.round()}', '${values.end.round()}'),
          onChanged: (v) {
            final min = v.start.round(), max = v.end.round();
            onChanged(NumRange<int>(min == 1 ? null : min, max == 5 ? null : max));
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(ends[0], style: Theme.of(context).textTheme.labelSmall),
              Text(ends[1], style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
        ),
      ],
    );
  }

  Widget _minSlider({
    required String title,
    required double? value,
    required double min,
    required double max,
    required int divisions,
    required String Function(double) format,
    required ValueChanged<double?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(title)),
            Text(value == null ? 'Any' : '≥ ${format(value)}',
                style: Theme.of(context).textTheme.labelLarge),
          ],
        ),
        Slider(
          value: value ?? min,
          min: min,
          max: max,
          divisions: divisions,
          label: value == null ? 'Any' : format(value),
          onChanged: (v) => onChanged(v <= min ? null : v),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final countries = ref.watch(usedCountriesProvider).value ?? const [];
    final roasters = ref.watch(roastersProvider).value ?? const [];

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Text('Filters', style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                TextButton(
                  onPressed: () => setState(() => f = f.clearFilters()),
                  child: const Text('Reset'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                const SectionLabel('Type'),
                _triState('Specialty coffee', f.specialty,
                    (v) => setState(() => f = f.copyWith(specialty: v))),
                _triState('Decaf', f.decaf,
                    (v) => setState(() => f = f.copyWith(decaf: v))),
                Row(
                  children: [
                    const Expanded(child: Text('Composition')),
                    SegmentedButton<Composition?>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: null, label: Text('Any')),
                        ButtonSegment(
                            value: Composition.singleOrigin, label: Text('Single')),
                        ButtonSegment(value: Composition.blend, label: Text('Blend')),
                      ],
                      selected: {f.composition},
                      onSelectionChanged: (s) =>
                          setState(() => f = f.copyWith(composition: s.first)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _chips(CoffeeForm.values, f.forms, (e) => e.label,
                    (s) => setState(() => f = f.copyWith(forms: s))),
                const SectionLabel('Origin country'),
                if (countries.isEmpty)
                  const Text('Countries appear here once your coffees have an origin.')
                else
                  _chips(countries, f.countries,
                      (c) => '${countryByCode(c)?.flag ?? ''} ${countryName(c)}',
                      (s) => setState(() => f = f.copyWith(countries: s))),
                const SectionLabel('Roast level'),
                _chips(RoastLevel.values, f.roastLevels, (e) => e.label,
                    (s) => setState(() => f = f.copyWith(roastLevels: s))),
                const SectionLabel('Profile'),
                _range('Acidity', f.acidity,
                    (r) => setState(() => f = f.copyWith(acidity: r))),
                _range('Body', f.body,
                    (r) => setState(() => f = f.copyWith(body: r)),
                    ends: const ['Light', 'Heavy']),
                const SectionLabel('Flavour family'),
                _chips(FlavorCategory.values, f.flavorCategories, (e) => e.label,
                    (s) => setState(() => f = f.copyWith(flavorCategories: s))),
                const SectionLabel('Process'),
                _chips(ProcessMethod.values, f.processes, (e) => e.label,
                    (s) => setState(() => f = f.copyWith(processes: s))),
                const SectionLabel('Best for'),
                _chips(BrewTarget.values, f.bestFor, (e) => e.label,
                    (s) => setState(() => f = f.copyWith(bestFor: s))),
                const SectionLabel('Scores'),
                _minSlider(
                  title: 'SCA score',
                  value: f.minSca,
                  min: 79,
                  max: 92,
                  divisions: 13,
                  format: (v) => v.toStringAsFixed(0),
                  onChanged: (v) => setState(() => f = f.copyWith(minSca: v)),
                ),
                _minSlider(
                  title: 'My rating',
                  value: f.minRating,
                  min: 0,
                  max: 5,
                  divisions: 10,
                  format: (v) => v.toStringAsFixed(1),
                  onChanged: (v) => setState(() => f = f.copyWith(minRating: v)),
                ),
                _minSlider(
                  title: 'Altitude',
                  value: f.minAltitude?.toDouble(),
                  min: 0,
                  max: 2400,
                  divisions: 24,
                  format: (v) => '${v.round()} m',
                  onChanged: (v) =>
                      setState(() => f = f.copyWith(minAltitude: v?.round())),
                ),
                if (roasters.isNotEmpty) ...[
                  const SectionLabel('Roaster / brand'),
                  _chips(roasters, f.roasters, (e) => e,
                      (s) => setState(() => f = f.copyWith(roasters: s))),
                ],
                const SectionLabel('Personal'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Favorites only'),
                  value: f.favoritesOnly,
                  onChanged: (v) => setState(() => f = f.copyWith(favoritesOnly: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Would buy again'),
                  value: f.wouldBuyAgainOnly,
                  onChanged: (v) =>
                      setState(() => f = f.copyWith(wouldBuyAgainOnly: v)),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    ref.read(filterProvider.notifier).update(f);
                    Navigator.pop(context);
                  },
                  child: Text(f.activeCount == 0
                      ? 'Show all'
                      : 'Apply ${f.activeCount} filters'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
