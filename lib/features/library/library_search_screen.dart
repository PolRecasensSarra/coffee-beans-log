import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../domain/coffee_filter.dart';
import '../../domain/countries.dart';
import '../../domain/models.dart';
import '../common/widgets.dart';

/// Live results for the text typed in the search view. They respect the
/// filters and shelf view already set on the library.
final _resultsProvider =
    FutureProvider.autoDispose.family<List<CoffeeListItem>, String>((ref, q) {
  ref.watch(dataRevisionProvider);
  final filter = ref.watch(filterProvider);
  return ref.watch(repositoryProvider).search(filter.copyWith(query: q));
});

/// Full-screen search over the library: recent searches and suggestions from
/// the user's own coffees while empty, live results while typing.
///
/// Submitting applies the text to the library list and goes back to it.
class LibrarySearchScreen extends ConsumerStatefulWidget {
  const LibrarySearchScreen({super.key});

  @override
  ConsumerState<LibrarySearchScreen> createState() => _LibrarySearchScreenState();
}

class _LibrarySearchScreenState extends ConsumerState<LibrarySearchScreen> {
  late final TextEditingController _text =
      TextEditingController(text: ref.read(filterProvider).query);
  late String _query = _text.text.trim();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _query = v.trim());
    });
    setState(() {}); // refresh the clear button
  }

  void _fill(String v) {
    _debounce?.cancel();
    _text.value = TextEditingValue(
      text: v,
      selection: TextSelection.collapsed(offset: v.length),
    );
    setState(() => _query = v.trim());
  }

  /// Shows [query] in the library list and closes the search.
  void _apply(String query) {
    final q = query.trim();
    ref.read(filterProvider.notifier).setQuery(q);
    ref.read(recentSearchesProvider.notifier).add(q);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        titleSpacing: 0,
        title: TextField(
          controller: _text,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _onChanged,
          onSubmitted: _apply,
          decoration: const InputDecoration(
            hintText: 'Name, roaster, origin, notes…',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
        ),
        actions: [
          if (_text.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear search',
              icon: const Icon(Icons.close),
              onPressed: () => _fill(''),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: scheme.outlineVariant),
        ),
      ),
      body: _query.isEmpty
          ? _Suggestions(onPick: _fill, onRecent: _apply)
          : _Results(query: _query, onShowAll: () => _apply(_query)),
    );
  }
}

class _Suggestions extends ConsumerWidget {
  const _Suggestions({required this.onPick, required this.onRecent});

  /// Puts a suggestion in the search field.
  final ValueChanged<String> onPick;

  /// Runs a recent search again.
  final ValueChanged<String> onRecent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recents = ref.watch(recentSearchesProvider);
    final roasters = ref.watch(roastersProvider).value ?? const [];
    final countries = ref.watch(usedCountriesProvider).value ?? const [];
    final notes = ref.watch(tastingNotesProvider).value ?? const [];
    final recentNotifier = ref.read(recentSearchesProvider.notifier);

    if (recents.isEmpty && roasters.isEmpty && countries.isEmpty && notes.isEmpty) {
      return const EmptyState(
        icon: Icons.search,
        title: 'Search your library',
        message: 'Find coffees by name, roaster, origin or tasting notes.',
      );
    }

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (recents.isNotEmpty) ...[
          _Header('Recent', action: TextButton(
            onPressed: recentNotifier.clear,
            child: const Text('Clear'),
          )),
          for (final r in recents)
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(r, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => onRecent(r),
              trailing: IconButton(
                tooltip: 'Remove from recent',
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => recentNotifier.remove(r),
              ),
            ),
        ],
        if (roasters.isNotEmpty)
          _ChipSection(
            title: 'Roasters',
            chips: [for (final r in roasters) (r, r)],
            onPick: onPick,
          ),
        if (countries.isNotEmpty)
          _ChipSection(
            title: 'Origins',
            chips: [
              for (final c in countries)
                ('${countryByCode(c)?.flag ?? ''} ${countryName(c)}'.trim(), countryName(c)),
            ],
            onPick: onPick,
          ),
        if (notes.isNotEmpty)
          _ChipSection(
            title: 'Tasting notes',
            chips: [for (final n in notes) (n, n)],
            onPick: onPick,
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title, {this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
      child: SizedBox(
        height: 36,
        child: Row(
          children: [
            Expanded(
              child: Text(title,
                  style: t.titleSmall?.copyWith(color: Theme.of(context).colorScheme.outline)),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

/// A titled group of suggestion chips. Long groups show the first
/// [collapsedCount] chips and a chip to reveal the rest.
class _ChipSection extends StatefulWidget {
  const _ChipSection({required this.title, required this.chips, required this.onPick});
  final String title;

  /// (label shown, text searched).
  final List<(String, String)> chips;
  final ValueChanged<String> onPick;

  static const collapsedCount = 12;

  @override
  State<_ChipSection> createState() => _ChipSectionState();
}

class _ChipSectionState extends State<_ChipSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final all = widget.chips;
    // Hiding a single chip behind "+1 more" saves nothing.
    final collapsible = all.length > _ChipSection.collapsedCount + 1;
    final shown = collapsible && !_expanded ? all.take(_ChipSection.collapsedCount) : all;
    final hidden = all.length - _ChipSection.collapsedCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(widget.title),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, value) in shown)
                ActionChip(label: Text(label), onPressed: () => widget.onPick(value)),
              if (collapsible)
                ActionChip(
                  avatar: Icon(_expanded ? Icons.expand_less : Icons.expand_more, size: 18),
                  label: Text(_expanded ? 'Show less' : '+$hidden more'),
                  onPressed: () => setState(() => _expanded = !_expanded),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({required this.query, required this.onShowAll});
  final String query;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(filterProvider);
    final results = ref.watch(_resultsProvider(query));
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final scoped = filter.shelf == ShelfView.onShelf || filter.activeCount > 0;

    final items = results.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (scoped) _ScopeBar(filter: filter),
        if (items != null && items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(plural(items.length, 'coffee'),
                      style: t.labelLarge?.copyWith(color: scheme.outline)),
                ),
                TextButton(onPressed: onShowAll, child: const Text('Show in library')),
              ],
            ),
          ),
        Expanded(
          child: switch (results) {
            AsyncValue(value: final items?) when items.isEmpty => EmptyState(
                icon: Icons.search_off,
                title: 'No coffees match',
                message: scoped
                    ? 'Try other words, or search all your coffees without filters.'
                    : 'Try other words.',
              ),
            AsyncValue(value: final items?) => ListView.builder(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: items.length,
                itemBuilder: (_, i) => _ResultTile(
                  item: items[i],
                  onOpen: () => ref.read(recentSearchesProvider.notifier).add(query),
                ),
              ),
            AsyncValue(:final error?) => EmptyState(
                icon: Icons.error_outline,
                title: 'Something went wrong',
                message: '$error',
              ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      ],
    );
  }
}

/// Says which library filters narrow the search, with a way out of them.
class _ScopeBar extends ConsumerWidget {
  const _ScopeBar({required this.filter});
  final CoffeeFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final parts = [
      if (filter.shelf == ShelfView.onShelf) 'on your shelf',
      if (filter.activeCount > 0) plural(filter.activeCount, 'filter'),
    ];
    return Material(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
        child: Row(
          children: [
            Icon(Icons.filter_alt_outlined, size: 18, color: scheme.onSecondaryContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Searching ${parts.join(' · ')}',
                style: TextStyle(color: scheme.onSecondaryContainer),
              ),
            ),
            TextButton(
              onPressed: () => ref.read(filterProvider.notifier).update(
                  filter.clearFilters().copyWith(shelf: ShelfView.all)),
              child: const Text('Search all'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.item, required this.onOpen});
  final CoffeeListItem item;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = item.coffee;
    final origin = c.origins.map((o) => countryName(o.countryCode)).join(', ');
    final subtitle = [
      if ((c.roaster ?? '').isNotEmpty) c.roaster!,
      if (origin.isNotEmpty) origin,
    ].join(' · ');
    return ListTile(
      leading: CoffeeThumb(coffee: c, size: 44, radius: 10),
      title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: subtitle.isEmpty
          ? null
          : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: () {
        onOpen();
        context.push('/coffee/${c.id}');
      },
    );
  }
}
