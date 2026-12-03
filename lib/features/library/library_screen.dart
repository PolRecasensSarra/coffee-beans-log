import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../domain/coffee_filter.dart';
import '../../domain/enums.dart';
import '../common/coffee_bean_icon.dart';
import '../common/widgets.dart';
import 'coffee_card.dart';
import 'filter_sheet.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  late final TextEditingController _search =
      TextEditingController(text: ref.read(filterProvider).query);
  Timer? _debounce;

  /// Non-null while picking two coffees to compare.
  List<int>? _compare;

  void _toggleCompare(int id) {
    final picked = _compare ?? [];
    setState(() {
      if (picked.contains(id)) {
        picked.remove(id);
      } else if (picked.length < 2) {
        picked.add(id);
      } else {
        showAppMessage(context, 'You can compare two coffees at a time', icon: Icons.info_outline);
      }
      _compare = picked;
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onQueryChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250),
        () => ref.read(filterProvider.notifier).setQuery(q));
    setState(() {}); // refresh clear button
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(filterProvider);
    final list = ref.watch(coffeeListProvider);
    final notifier = ref.read(filterProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    final compare = _compare;
    return Scaffold(
      floatingActionButton: compare != null
          ? FloatingActionButton.extended(
              onPressed: compare.length == 2
                  ? () {
                      final ids = [...compare];
                      setState(() => _compare = null);
                      context.push('/compare?a=${ids[0]}&b=${ids[1]}');
                    }
                  : null,
              backgroundColor: compare.length == 2 ? null : scheme.surfaceContainerHighest,
              icon: const Icon(Icons.compare_arrows),
              label: Text(compare.length == 2 ? 'Compare' : 'Pick ${2 - compare.length} more'),
            )
          : FloatingActionButton.extended(
              onPressed: () => showAddCoffeeSheet(context),
              icon: const Icon(Icons.add),
              label: const Text('Add coffee'),
            ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            floating: true,
            snap: true,
            leading: compare == null
                ? null
                : IconButton(
                    tooltip: 'Stop comparing',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _compare = null),
                  ),
            title: compare == null
                ? const _Wordmark()
                : Text('Compare · ${compare.length}/2 selected'),
            // Compare is on standby: the screen and route exist, but there is
            // no entry point in the UI for now (see ROADMAP.md).
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(116),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(
                  children: [
                    SearchBar(
                      controller: _search,
                      hintText: 'Search name, roaster, country, notes…',
                      leading: const Icon(Icons.search),
                      elevation: const WidgetStatePropertyAll(0),
                      shape: WidgetStatePropertyAll(RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12))),
                      onChanged: _onQueryChanged,
                      trailing: [
                        if (_search.text.isNotEmpty)
                          IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _search.clear();
                              _onQueryChanged('');
                            },
                          ),
                        Badge(
                          isLabelVisible: filter.activeCount > 0,
                          label: Text('${filter.activeCount}'),
                          child: IconButton(
                            tooltip: 'Filters',
                            icon: const Icon(Icons.tune),
                            onPressed: () => showFilterSheet(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          if (filter.activeCount > 0)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: InputChip(
                                label: Text(plural(filter.activeCount, 'filter')),
                                onDeleted: notifier.clear,
                                onPressed: () => showFilterSheet(context),
                              ),
                            ),
                          _QuickChip(
                            label: 'Specialty',
                            selected: filter.specialty == true,
                            onTap: (v) => notifier.update(
                                filter.copyWith(specialty: v ? true : null)),
                          ),
                          _QuickChip(
                            label: 'Favourites',
                            selected: filter.favoritesOnly,
                            onTap: (v) => notifier
                                .update(filter.copyWith(favoritesOnly: v)),
                          ),
                          for (final f in CoffeeForm.values)
                            _QuickChip(
                              label: f.label,
                              selected: filter.forms.contains(f),
                              onTap: (v) => notifier.update(filter.copyWith(
                                forms: v
                                    ? {...filter.forms, f}
                                    : ({...filter.forms}..remove(f)),
                              )),
                            ),
                          for (final t in [BrewTarget.espresso, BrewTarget.filter])
                            _QuickChip(
                              label: 'For ${t.label.toLowerCase()}',
                              selected: filter.bestFor.contains(t),
                              onTap: (v) => notifier.update(filter.copyWith(
                                bestFor: v
                                    ? {...filter.bestFor, t}
                                    : ({...filter.bestFor}..remove(t)),
                              )),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            sliver: SliverToBoxAdapter(
              child: SegmentedButton<ShelfView>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                      value: ShelfView.onShelf,
                      icon: Icon(Icons.inventory_2_outlined),
                      label: Text('On my shelf')),
                  ButtonSegment(
                      value: ShelfView.all,
                      icon: Icon(Icons.history),
                      label: Text('All coffees')),
                ],
                selected: {filter.shelf},
                onSelectionChanged: (v) => notifier.update(filter.copyWith(shelf: v.first)),
              ),
            ),
          ),
          ...list.when(
      skipLoadingOnReload: true,
            data: (items) {
              if (items.isEmpty) {
                final searching =
                    filter.query.isNotEmpty || filter.activeCount > 0;
                final shelfOnly = filter.shelf == ShelfView.onShelf;
                return [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: (!searching && shelfOnly && (ref.watch(statsProvider).value?.coffeeCount ?? 0) > 0)
                        ? EmptyState(
                            icon: Icons.inventory_2_outlined,
                            title: 'Your shelf is empty',
                            message: 'Every bag you logged is finished. Add a new one, or look '
                                'at all the coffees you have had.',
                            action: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                              FilledButton.icon(
                                onPressed: () => showAddCoffeeSheet(context),
                                icon: const Icon(Icons.add),
                                label: const Text('Add coffee'),
                              ),
                              OutlinedButton(
                                onPressed: () =>
                                    notifier.update(filter.copyWith(shelf: ShelfView.all)),
                                child: const Text('Show all coffees'),
                              ),
                            ]),
                          )
                        : searching
                        ? EmptyState(
                            icon: Icons.search_off,
                            title: 'No coffees match',
                            message: 'Try another search or clear the filters.',
                            action: OutlinedButton(
                              onPressed: () {
                                _search.clear();
                                notifier.update(filter.clearFilters().copyWith(query: ''));
                              },
                              child: const Text('Clear search'),
                            ),
                          )
                        : EmptyState(
                            icon: Icons.coffee_maker_outlined,
                            title: 'Your coffee shelf is empty',
                            message:
                                'Scan the barcode of your next bag or add it by name.',
                            action: FilledButton.icon(
                              onPressed: () => showAddCoffeeSheet(context),
                              icon: const Icon(Icons.add),
                              label: const Text('Add your first coffee'),
                            ),
                          ),
                  ),
                ];
              }
              return [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        Text(
                          plural(items.length, 'coffee'),
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(color: scheme.outline),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => showSortSheet(context),
                              icon: const Icon(Icons.swap_vert, size: 20),
                              label: Text(
                                filter.sort.describe(filter.sortReversed),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  sliver: SliverList.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final id = items[i].coffee.id!;
                      return CoffeeCard(
                        item: items[i],
                        selected: compare?.contains(id),
                        onTap: compare == null ? null : () => _toggleCompare(id),
                        onLongPress: compare == null ? null : () => _toggleCompare(id),
                      );
                    },
                  ),
                ),
              ];
            },
            loading: () => [
              const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator())),
            ],
            error: (e, _) => [
              SliverFillRemaining(
                child: EmptyState(
                    icon: Icons.error_outline,
                    title: 'Something went wrong',
                    message: '$e'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// App name as the library header: "Remem" + "brew" in the accent colour.
class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
          color: scheme.onSurface,
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CoffeeBeanIcon(color: scheme.primary, size: 26),
        const SizedBox(width: 8),
        Text.rich(
          TextSpan(children: [
            const TextSpan(text: 'Remem'),
            TextSpan(text: 'brew', style: TextStyle(color: scheme.primary)),
          ]),
          style: style,
        ),
      ],
    );
  }
}

/// Sort field + direction picker.
void showSortSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _SortSheet(),
  );
}

class _SortSheet extends ConsumerWidget {
  const _SortSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(filterProvider);
    final notifier = ref.read(filterProvider.notifier);
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Sort by', style: t.titleLarge),
            const SizedBox(height: 8),
            RadioGroup<SortOption>(
              groupValue: filter.sort,
              onChanged: (s) {
                if (s != null) notifier.setSort(s);
              },
              child: Column(
                children: [
                  for (final s in SortOption.values)
                    RadioListTile<SortOption>(
                      contentPadding: EdgeInsets.zero,
                      value: s,
                      title: Text(s.label),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text('Order', style: t.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  icon: const Icon(Icons.arrow_downward),
                  label: Text(filter.sort.naturalOrder),
                ),
                ButtonSegment(
                  value: true,
                  icon: const Icon(Icons.arrow_upward),
                  label: Text(filter.sort.reversedOrder),
                ),
              ],
              selected: {filter.sortReversed},
              onSelectionChanged: (v) =>
                  notifier.setSort(filter.sort, reversed: v.first),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final ValueChanged<bool> onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(label: Text(label), selected: selected, onSelected: onTap),
    );
  }
}

/// Bottom sheet with the three ways of adding a coffee.
void showAddCoffeeSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.qr_code_scanner),
            title: const Text('Scan barcode'),
            subtitle: const Text('Look it up in Open Food Facts'),
            onTap: () {
              Navigator.pop(sheet);
              context.push('/scan');
            },
          ),
          ListTile(
            leading: const Icon(Icons.travel_explore),
            title: const Text('Search by name'),
            subtitle: const Text('Your library and Open Food Facts'),
            onTap: () {
              Navigator.pop(sheet);
              context.push('/lookup');
            },
          ),
          ListTile(
            leading: const Icon(Icons.edit_note),
            title: const Text('Enter manually'),
            subtitle: const Text('Fill in the coffee sheet yourself'),
            onTap: () {
              Navigator.pop(sheet);
              context.push('/add');
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
