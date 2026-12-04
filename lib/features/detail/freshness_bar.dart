import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/freshness.dart';
import '../common/widgets.dart';

/// A bag's freshness timeline: resting → at its best → use soon → past,
/// each segment as long as it lasts, with a marker on today.
class FreshnessTimeline extends StatelessWidget {
  const FreshnessTimeline({super.key, required this.freshness});
  final Freshness freshness;

  static int _days(DateTime a, DateTime b) => b.difference(a).inDays;

  @override
  Widget build(BuildContext context) {
    final f = freshness;
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final df = DateFormat.MMMd();

    final rest = _days(f.roastDate, f.readyOn);
    final peak = _days(f.readyOn, f.useSoonFrom);
    final soon = _days(f.useSoonFrom, f.bestUntil);
    const past = 10; // a short tail, so "past its best" is visible
    final total = rest + peak + soon + past;
    final today = DateTime(f.now.year, f.now.month, f.now.day);
    final at = (_days(f.roastDate, today) / total).clamp(0.0, 1.0);

    final segments = [
      (FreshnessStage.resting, rest),
      (FreshnessStage.peak, peak),
      (FreshnessStage.useSoon, soon),
      (FreshnessStage.past, past),
    ].where((s) => s.$2 > 0).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FreshnessBadge(freshness: f, style: t.titleSmall),
        const SizedBox(height: 12),
        SizedBox(
          height: 18,
          child: LayoutBuilder(
            builder: (context, c) {
              final x = (c.maxWidth * at).clamp(0.0, c.maxWidth - 4);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 5,
                    child: Row(
                      children: [
                        for (var i = 0; i < segments.length; i++) ...[
                          Expanded(
                            flex: segments[i].$2,
                            child: Container(
                              height: 8,
                              decoration: BoxDecoration(
                                color: segments[i].$1.color.withValues(
                                  alpha: segments[i].$1 == f.stage ? 1 : 0.35,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          if (i < segments.length - 1) const SizedBox(width: 3),
                        ],
                      ],
                    ),
                  ),
                  // Today.
                  Positioned(
                    left: x,
                    top: 0,
                    child: Container(
                      width: 4,
                      height: 18,
                      decoration: BoxDecoration(
                        color: scheme.onSurface,
                        borderRadius: BorderRadius.circular(2),
                        border: Border.all(color: scheme.surface, width: 1),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text('Roasted ${df.format(f.roastDate)}', style: t.bodySmall),
            const Spacer(),
            Text('Best until ${df.format(f.bestUntil)}', style: t.bodySmall),
          ],
        ),
      ],
    );
  }
}
