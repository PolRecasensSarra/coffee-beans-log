import 'package:flutter/material.dart';

import '../../domain/countries.dart';
import '../../domain/flavor_wheel.dart';
import '../common/widgets.dart';

/// Editable list of flavour tags with a flavour-wheel picker.
class TagEditor extends StatelessWidget {
  const TagEditor({super.key, required this.tags, required this.onChanged, this.addLabel = 'Add notes'});
  final List<String> tags;
  final ValueChanged<List<String>> onChanged;
  final String addLabel;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final t in tags)
          FlavorTagChip(tag: t, onDeleted: () => onChanged([...tags]..remove(t))),
        ActionChip(
          avatar: const Icon(Icons.add, size: 18),
          label: Text(addLabel),
          onPressed: () async {
            final result = await showModalBottomSheet<List<String>>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              useSafeArea: true,
              builder: (_) => _TagPickerSheet(initial: tags),
            );
            if (result != null) onChanged(result);
          },
        ),
      ],
    );
  }
}

class _TagPickerSheet extends StatefulWidget {
  const _TagPickerSheet({required this.initial});
  final List<String> initial;

  @override
  State<_TagPickerSheet> createState() => _TagPickerSheetState();
}

class _TagPickerSheetState extends State<_TagPickerSheet> {
  late final List<String> selected = [...widget.initial];
  final _search = TextEditingController();

  bool _has(String t) => selected.any((s) => s.toLowerCase() == t.toLowerCase());

  void _toggle(String t) => setState(() {
        if (_has(t)) {
          selected.removeWhere((s) => s.toLowerCase() == t.toLowerCase());
        } else {
          selected.add(t);
        }
      });

  @override
  Widget build(BuildContext context) {
    final q = _search.text.trim().toLowerCase();
    final custom = _search.text.trim();
    final exists = FlavorCategory.values
        .expand((c) => c.descriptors)
        .any((d) => d.toLowerCase() == q);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _search,
              autofocus: false,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search or type a custom note',
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty && !_has(v.trim())) _toggle(v.trim());
                _search.clear();
                setState(() {});
              },
            ),
          ),
          if (custom.isNotEmpty && !exists && !_has(custom))
            ListTile(
              leading: const Icon(Icons.add),
              title: Text('Add "$custom"'),
              onTap: () {
                _toggle(custom);
                _search.clear();
              },
            ),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                if (selected.isNotEmpty) ...[
                  const SectionLabel('Selected'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final t in selected)
                      FlavorTagChip(tag: t, onDeleted: () => _toggle(t)),
                  ]),
                ],
                for (final cat in FlavorCategory.values)
                  if (cat.descriptors.any((d) => q.isEmpty || d.toLowerCase().contains(q))) ...[
                    SectionLabel(cat.label),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final d in cat.descriptors)
                        if (q.isEmpty || d.toLowerCase().contains(q))
                          FilterChip(
                            label: Text(d),
                            selected: _has(d),
                            selectedColor: cat.color.withValues(alpha: 0.3),
                            onSelected: (_) => _toggle(d),
                          ),
                    ]),
                  ],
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
                  onPressed: () => Navigator.pop(context, selected),
                  child: Text('Done (${selected.length})'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Searchable country picker dialog.
Future<String?> pickCountry(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const _CountryPicker(),
  );
}

class _CountryPicker extends StatefulWidget {
  const _CountryPicker();
  @override
  State<_CountryPicker> createState() => _CountryPickerState();
}

class _CountryPickerState extends State<_CountryPicker> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final list = coffeeCountries
        .where((c) => c.name.toLowerCase().contains(q.toLowerCase()))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search), hintText: 'Search country'),
              onChanged: (v) => setState(() => q = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: scroll,
              itemCount: list.length,
              itemBuilder: (_, i) => ListTile(
                leading: Text(list[i].flag, style: const TextStyle(fontSize: 24)),
                title: Text(list[i].name),
                subtitle: Text(list[i].continent),
                onTap: () => Navigator.pop(context, list[i].code),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 0..5 slider where 0 means "not rated".
class ScaleSlider extends StatelessWidget {
  const ScaleSlider({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.low = 'Low',
    this.high = 'High',
  });
  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;
  final String low;
  final String high;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        SizedBox(width: 96, child: Text(label)),
        Text(low, style: t.labelSmall),
        Expanded(
          child: Slider(
            value: (value ?? 0).toDouble(),
            min: 0,
            max: 5,
            divisions: 5,
            label: value == null ? 'Not set' : '$value',
            onChanged: (v) => onChanged(v == 0 ? null : v.round()),
          ),
        ),
        Text(high, style: t.labelSmall),
        SizedBox(
            width: 24,
            child: Text(value == null ? '–' : '$value',
                textAlign: TextAlign.right, style: t.labelLarge)),
      ],
    );
  }
}

/// Text field with suggestions from previously used values.
class SuggestField extends StatefulWidget {
  const SuggestField({
    super.key,
    required this.controller,
    required this.suggestions,
    required this.label,
  });
  final TextEditingController controller;
  final List<String> suggestions;
  final String label;

  @override
  State<SuggestField> createState() => _SuggestFieldState();
}

class _SuggestFieldState extends State<SuggestField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focus,
      optionsBuilder: (v) {
        final q = v.text.trim().toLowerCase();
        if (q.isEmpty) return const Iterable<String>.empty();
        return widget.suggestions
            .where((s) => s.toLowerCase().contains(q) && s.toLowerCase() != q);
      },
      fieldViewBuilder: (context, controller, focus, _) => TextField(
        controller: controller,
        focusNode: focus,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: widget.label),
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240, maxWidth: 360),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final o in options)
                  ListTile(title: Text(o), onTap: () => onSelected(o)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Looks like a text field but opens a picker when tapped, so it is clear
/// the value can be chosen and changed.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.onTap,
    this.value,
    this.placeholder,
  });
  final String label;
  final String? value;
  final String? placeholder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final hasValue = value != null && value!.trim().isNotEmpty;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          floatingLabelBehavior: FloatingLabelBehavior.always,
          suffixIcon: const Icon(Icons.arrow_drop_down),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
        ),
        child: Text(
          hasValue ? value! : (placeholder ?? 'Choose'),
          style: hasValue
              ? t.bodyLarge
              : t.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
