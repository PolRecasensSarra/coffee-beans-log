import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:intl/intl.dart';
import '../../domain/freshness.dart';

import '../../domain/models.dart';
import '../common/widgets.dart';

class CoffeeCard extends ConsumerWidget {
  const CoffeeCard({
    super.key,
    required this.item,
    this.selected,
    this.onTap,
    this.onLongPress,
  });
  final CoffeeListItem item;

  /// Non-null while picking coffees to compare: shows a check mark.
  final bool? selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = item.coffee;
    final freshness = Freshness.of(c,
        roastDate: item.lastRoastDate,
        openedDate: item.lastOpenedDate,
        finishedDate: item.lastFinishedDate);
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final notes = c.roasterNotes.isNotEmpty ? c.roasterNotes : c.flavorTags;

    final isSelected = selected == true;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isSelected ? BorderSide(color: scheme.primary, width: 2) : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap ?? () => context.push('/coffee/${c.id}'),
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(children: [
                Hero(tag: 'coffee-thumb-${c.id}', child: CoffeeThumb(coffee: c, size: 76)),
                if (selected != null)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Icon(
                      isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: isSelected ? scheme.primary : Colors.white,
                      shadows: const [Shadow(blurRadius: 4, color: Colors.black45)],
                    ),
                  ),
              ]),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.displayRoaster.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.labelSmall?.copyWith(color: scheme.outline),
                          ),
                        ),
                        if (c.isFavorite)
                          Icon(Icons.star_rounded, size: 18, color: Colors.amber.shade700),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(c.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    OriginFlags(origins: c.origins),
                    if (notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        notes.take(3).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(fontStyle: FontStyle.italic),
                      ),
                    ],
                    if (freshness != null) ...[
                      const SizedBox(height: 4),
                      FreshnessBadge(freshness: freshness),
                    ] else if (item.lastFinishedDate != null) ...[
                      const SizedBox(height: 4),
                      Text('Finished ${DateFormat.MMMd().format(item.lastFinishedDate!)}',
                          style: t.labelMedium?.copyWith(color: scheme.outline)),
                    ],
                    if (item.favoriteRecipe != null) ...[
                      const SizedBox(height: 4),
                      Row(children: [
                        Icon(Icons.bookmark, size: 14, color: scheme.primary),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(item.favoriteRecipe!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.labelMedium?.copyWith(color: scheme.primary)),
                        ),
                      ]),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (c.roastLevel != null)
                          SizedBox(width: 56, child: RoastBar(level: c.roastLevel, height: 5)),
                        if (c.roastLevel != null) const SizedBox(width: 8),
                        if (c.scaScore != null) ...[
                          ScaBadge(score: c.scaScore!),
                          const SizedBox(width: 8),
                        ] else if (c.isSpecialty) ...[
                          Text('Specialty',
                              style: t.labelSmall?.copyWith(color: scheme.tertiary)),
                          const SizedBox(width: 8),
                        ],
                        // Takes the remaining width; the stars shrink instead of
                        // overflowing on narrow phones.
                        if (c.rating != null)
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: RatingStars(rating: c.rating, size: 14),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
