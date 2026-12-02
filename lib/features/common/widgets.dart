import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../domain/countries.dart';
import '../../domain/enums.dart';
import '../../domain/flavor_wheel.dart';
import '../../domain/models.dart';

/// Bag photo, or a roast-coloured placeholder.
class CoffeeThumb extends StatelessWidget {
  const CoffeeThumb({super.key, required this.coffee, this.size = 64, this.radius = 12});
  final Coffee coffee;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final path = coffee.photoPath;
    final hasPhoto = path != null && File(path).existsSync();
    final color = coffee.roastLevel == null
        ? Theme.of(context).colorScheme.secondaryContainer
        : AppTheme.roastColor(coffee.roastLevel!);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: hasPhoto
            ? Image.file(File(path), fit: BoxFit.cover, cacheWidth: (size * 3).round())
            : DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color.withValues(alpha: 0.75), color],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Icon(
                  coffee.form == CoffeeForm.ground ? Icons.grain : Icons.coffee,
                  color: Colors.white.withValues(alpha: 0.85),
                  size: size * 0.45,
                ),
              ),
      ),
    );
  }
}

/// Five segment roast scale (light → dark) highlighting the current level.
class RoastBar extends StatelessWidget {
  const RoastBar({super.key, required this.level, this.height = 8, this.showLabels = false});
  final RoastLevel? level;
  final double height;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (final r in RoastLevel.values) ...[
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: r == level ? height * 1.6 : height,
                  decoration: BoxDecoration(
                    color: level == null
                        ? scheme.outlineVariant
                        : AppTheme.roastColor(r)
                            .withValues(alpha: r == level ? 1 : 0.28),
                    borderRadius: BorderRadius.circular(height),
                    border: r == level
                        ? Border.all(color: scheme.onSurface, width: 1.5)
                        : null,
                  ),
                ),
              ),
              if (r != RoastLevel.dark) const SizedBox(width: 3),
            ],
          ],
        ),
        if (showLabels) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('LIGHT',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: level == RoastLevel.light ? FontWeight.bold : null)),
              Text(
                  (level == null
                          ? 'NOT SET'
                          : (level == RoastLevel.light || level == RoastLevel.dark)
                              ? ''
                              : level!.label)
                      .toUpperCase(),
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              Text('DARK',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: level == RoastLevel.dark ? FontWeight.bold : null)),
            ],
          ),
        ],
      ],
    );
  }
}

class ScaBadge extends StatelessWidget {
  const ScaBadge({super.key, required this.score, this.large = false});
  final double score;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 86 → "86", 86.5 → "86.5", 86.25 → "86.25"
    final text = score
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? 12 : 8, vertical: large ? 6 : 3),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'SCA $text',
        style: (large
                ? Theme.of(context).textTheme.labelLarge
                : Theme.of(context).textTheme.labelSmall)
            ?.copyWith(
                color: scheme.onTertiaryContainer, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.rating, this.size = 16});
  final double? rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Colors.amber.shade700;
    final r = rating ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            r >= i
                ? Icons.star_rounded
                : (r >= i - 0.5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
            size: size,
            color: rating == null ? Theme.of(context).disabledColor : color,
          ),
      ],
    );
  }
}

/// Tappable 0–5 rating with half stars (tap twice on a star for half).
class RatingInput extends StatelessWidget {
  const RatingInput({super.key, required this.value, required this.onChanged, this.size = 32});
  final double? value;
  final ValueChanged<double?> onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Colors.amber.shade700;
    final r = value ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          InkResponse(
            radius: size * 0.7,
            onTap: () {
              // full → half → full cycling on the same star
              if (r == i) {
                onChanged(i - 0.5);
              } else if (r == i - 0.5 && i == 1) {
                onChanged(null);
              } else {
                onChanged(i.toDouble());
              }
            },
            child: Icon(
              r >= i
                  ? Icons.star_rounded
                  : (r >= i - 0.5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
              size: size,
              color: color,
            ),
          ),
        if (value != null) ...[
          const SizedBox(width: 8),
          Text(value!.toStringAsFixed(1), style: Theme.of(context).textTheme.titleMedium),
        ],
      ],
    );
  }
}

/// Horizontal 1..max scale drawn as pills (acidity, body, …).
class PillScale extends StatelessWidget {
  const PillScale({super.key, required this.value, this.max = 5, this.color});
  final int? value;
  final int max;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.primary;
    return Row(
      children: [
        for (var i = 1; i <= max; i++) ...[
          Expanded(
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                color: (value ?? 0) >= i ? c : scheme.outlineVariant.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          if (i < max) const SizedBox(width: 4),
        ],
      ],
    );
  }
}

/// N icons, the first [value] of them highlighted (temperature, strength).
class LevelIcons extends StatelessWidget {
  const LevelIcons({super.key, required this.value, required this.max, required this.icon, this.size = 22});
  final int value;
  final int max;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= max; i++)
          Icon(icon,
              size: size,
              color: i <= value ? scheme.primary : scheme.outlineVariant),
      ],
    );
  }
}

class OriginFlags extends StatelessWidget {
  const OriginFlags({super.key, required this.origins, this.style});
  final List<Origin> origins;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (origins.isEmpty) return const SizedBox.shrink();
    final text = origins
        .map((o) => '${countryByCode(o.countryCode)?.flag ?? ''} ${countryName(o.countryCode)}')
        .join('  ·  ');
    return Text(text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style ?? Theme.of(context).textTheme.bodySmall);
  }
}

/// Small uppercase label used as section heading.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.primary,
                  ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Read-only flavour tag chips, tinted with their flavour-wheel category.
class FlavorTagWrap extends StatelessWidget {
  const FlavorTagWrap({super.key, required this.tags});
  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [for (final t in tags) FlavorTagChip(tag: t)],
    );
  }
}

class FlavorTagChip extends StatelessWidget {
  const FlavorTagChip({super.key, required this.tag, this.onDeleted});
  final String tag;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    final cat = categoryOfTag(tag);
    final scheme = Theme.of(context).colorScheme;
    final base = cat?.color ?? scheme.secondary;
    return Chip(
      label: Text(tag),
      visualDensity: VisualDensity.compact,
      side: BorderSide(color: base.withValues(alpha: 0.5)),
      backgroundColor: base.withValues(alpha: 0.14),
      avatar: CircleAvatar(backgroundColor: base, radius: 5),
      onDeleted: onDeleted,
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text(title, style: t.titleLarge, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(message!, style: t.bodyMedium, textAlign: TextAlign.center),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
