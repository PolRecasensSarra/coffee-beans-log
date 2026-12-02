import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../domain/models.dart';

/// Radar chart of the 1–5 sensory profile.
class SensoryRadar extends StatelessWidget {
  const SensoryRadar({super.key, required this.coffee});
  final Coffee coffee;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final axes = <(String, int?)>[
      ('Acidity', coffee.acidity),
      ('Body', coffee.body),
      ('Sweetness', coffee.sweetness),
      ('Bitterness', coffee.bitterness),
      ('Aftertaste', coffee.aftertaste),
    ];
    RadarDataSet fixed(double v) => RadarDataSet(
          dataEntries: [for (final _ in axes) RadarEntry(value: v)],
          fillColor: Colors.transparent,
          borderColor: Colors.transparent,
          entryRadius: 0,
          borderWidth: 0,
        );

    return RadarChart(
      RadarChartData(
        radarShape: RadarShape.polygon,
        tickCount: 5,
        ticksTextStyle: const TextStyle(color: Colors.transparent, fontSize: 1),
        tickBorderData: BorderSide(color: scheme.outlineVariant),
        gridBorderData: BorderSide(color: scheme.outlineVariant),
        radarBorderData: BorderSide(color: scheme.outline),
        titlePositionPercentageOffset: 0.18,
        titleTextStyle: Theme.of(context).textTheme.labelMedium,
        getTitle: (i, _) => RadarChartTitle(text: axes[i].$1),
        dataSets: [
          // Invisible sets pin the scale to 0..5.
          fixed(0),
          fixed(5),
          RadarDataSet(
            dataEntries: [for (final a in axes) RadarEntry(value: (a.$2 ?? 0).toDouble())],
            fillColor: scheme.primary.withValues(alpha: 0.25),
            borderColor: scheme.primary,
            borderWidth: 2,
            entryRadius: 3,
          ),
        ],
      ),
    );
  }
}
