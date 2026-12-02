import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/coffee_repository.dart';
import '../../domain/countries.dart';
import '../../domain/enums.dart';
import '../common/widgets.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(statsProvider);
    final currency = ref.watch(settingsProvider.select((s) => s.currency));
    return Scaffold(
      appBar: AppBar(title: const Text('Stats')),
      body: stats.when(
      skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (s) => s.coffeeCount == 0
            ? const EmptyState(
                icon: Icons.insights,
                title: 'No stats yet',
                message: 'Add a few coffees to see where your beans come from.')
            : _StatsBody(stats: s, currency: currency),
      ),
    );
  }
}

class _StatsBody extends StatelessWidget {
  const _StatsBody({required this.stats, required this.currency});
  final LibraryStats stats;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final money = NumberFormat.simpleCurrency(name: currency);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        const SizedBox(height: 8),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          // Fixed height that grows with the system font size, so tiles
          // never clip on narrow phones (360 dp) or with large text.
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 52 + MediaQuery.textScalerOf(context).scale(52),
          ),
          children: [
            _StatTile(label: 'Coffees', value: '${s.coffeeCount}', icon: Icons.coffee),
            _StatTile(
                label: 'Specialty',
                value: '${s.specialtyCount}',
                icon: Icons.workspace_premium_outlined),
            _StatTile(
                label: 'Purchases', value: '${s.purchaseCount}', icon: Icons.shopping_bag_outlined),
            _StatTile(
                label: 'Spent ($currency)',
                value: money.format(s.totalSpent),
                icon: Icons.payments_outlined),
            _StatTile(
                label: 'Coffee bought',
                value: '${s.totalKg.toStringAsFixed(s.totalKg < 10 ? 2 : 1)} kg',
                icon: Icons.scale_outlined),
            _StatTile(
                label: 'Avg. rating',
                value: s.averageRating == null ? '–' : s.averageRating!.toStringAsFixed(1),
                icon: Icons.star_outline),
          ],
        ),
        if (s.byCountry.isNotEmpty) ...[
          const SectionLabel('Origins tried'),
          _Bars(entries: {
            for (final e in s.byCountry.entries)
              '${countryByCode(e.key)?.flag ?? ''} ${countryName(e.key)}': e.value,
          }),
        ],
        if (s.byRoast.isNotEmpty) ...[
          const SectionLabel('Roast levels'),
          _Bars(
            entries: {
              for (final r in RoastLevel.values)
                if (s.byRoast[r] != null) r.label: s.byRoast[r]!,
            },
            colors: {
              for (final r in RoastLevel.values) r.label: AppTheme.roastColor(r),
            },
          ),
        ],
        if (s.byProcess.isNotEmpty) ...[
          const SectionLabel('Processes'),
          _Bars(entries: {for (final e in s.byProcess.entries) e.key.label: e.value}),
        ],
        if (s.topRated.isNotEmpty) ...[
          const SectionLabel('Top rated'),
          Card(
            child: Column(
              children: [
                for (final c in s.topRated)
                  ListTile(
                    leading: CoffeeThumb(coffee: c, size: 40, radius: 8),
                    title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(c.displayRoaster),
                    trailing: RatingStars(rating: c.rating, size: 14),
                    onTap: () => context.push('/coffee/${c.id}'),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.max,
          children: [
            Icon(icon, color: scheme.primary, size: 20),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}

/// Simple horizontal bar list (label, bar, count).
class _Bars extends StatelessWidget {
  const _Bars({required this.entries, this.colors});
  final Map<String, int> entries;
  final Map<String, Color>? colors;

  @override
  Widget build(BuildContext context) {
    final max = entries.values.fold<int>(1, (a, b) => a > b ? a : b);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (final e in entries.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                    width: 130,
                    child: Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: e.value / max,
                      minHeight: 12,
                      color: colors?[e.key] ?? scheme.primary,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ),
                ),
                SizedBox(
                    width: 32,
                    child: Text('${e.value}',
                        textAlign: TextAlign.right,
                        style: Theme.of(context).textTheme.labelLarge)),
              ],
            ),
          ),
      ],
    );
  }
}
