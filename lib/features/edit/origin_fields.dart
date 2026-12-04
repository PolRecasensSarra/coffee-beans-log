import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/countries.dart';
import '../../domain/models.dart';
import 'form_widgets.dart';

/// Text fields of one origin component (or of a coffee without origins).
class OriginControllers {
  OriginControllers();

  OriginControllers.fromOrigin(Origin o) {
    region.text = o.region ?? '';
    _fill(o.producer, o.altitudeMin, o.altitudeMax, o.varieties, o.harvest);
    percent.text = o.percent?.toString() ?? '';
  }

  /// The coffee-level values, used while the coffee has no origin.
  OriginControllers.fromCoffee(Coffee c) {
    _fill(c.producer, c.altitudeMin, c.altitudeMax, c.varieties, c.harvest);
  }

  final region = TextEditingController();
  final producer = TextEditingController();
  final altMin = TextEditingController();
  final altMax = TextEditingController();
  final varieties = TextEditingController();
  final harvest = TextEditingController();
  final percent = TextEditingController();

  List<TextEditingController> get all =>
      [region, producer, altMin, altMax, varieties, harvest, percent];

  void _fill(String? p, int? min, int? max, String? v, String? h) {
    producer.text = p ?? '';
    altMin.text = min?.toString() ?? '';
    altMax.text = max?.toString() ?? '';
    varieties.text = v ?? '';
    harvest.text = h ?? '';
  }

  static String? _text(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();
  static int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  /// Altitude range; a single value fills both ends.
  (int?, int?) get _altitude {
    final min = _int(altMin), max = _int(altMax);
    return (min ?? max, max ?? min);
  }

  int? get percentValue => _int(percent);

  void writeTo(Origin o) {
    final (min, max) = _altitude;
    o
      ..region = _text(region)
      ..producer = _text(producer)
      ..altitudeMin = min
      ..altitudeMax = max
      ..varieties = _text(varieties)
      ..harvest = _text(harvest)
      ..percent = percentValue;
  }

  void writeToCoffee(Coffee c) {
    final (min, max) = _altitude;
    c
      ..producer = _text(producer)
      ..altitudeMin = min
      ..altitudeMax = max
      ..varieties = _text(varieties)
      ..harvest = _text(harvest);
  }

  void dispose() {
    for (final c in all) {
      c.dispose();
    }
  }
}

String countryLabel(String code) =>
    '${countryByCode(code)?.flag ?? ''} ${countryName(code)}'.trim();

/// "From" / "To" stay visible inside the box (unlike prefixText, which
/// only shows while typing), next to a lighter example value.
InputDecoration rangeDecoration(BuildContext context, String prefix, String example) =>
    InputDecoration(
      hintText: example,
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: 14, right: 6),
        child: Text(prefix,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    );

/// Region, farm, altitude, variety, harvest and (for blends) share of one
/// component.
class OriginDetailFields extends StatelessWidget {
  const OriginDetailFields({
    super.key,
    required this.controllers,
    this.showRegion = true,
    this.showPercent = false,
  });
  final OriginControllers controllers;
  final bool showRegion;
  final bool showPercent;

  @override
  Widget build(BuildContext context) {
    final f = controllers;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (showRegion)
        Labeled(
          label: 'Region',
          child: TextField(
            controller: f.region,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Huila'),
          ),
        ),
      Labeled(
        label: 'Producer / farm',
        child: TextField(
          controller: f.producer,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Finca El Paraíso'),
        ),
      ),
      Labeled(
        label: 'Altitude (m)',
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: f.altMin,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: rangeDecoration(context, 'From', '1700'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: f.altMax,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: rangeDecoration(context, 'To', '1900'),
            ),
          ),
        ]),
      ),
      Labeled(
        label: 'Variety',
        child: TextField(
          controller: f.varieties,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Bourbon, Caturra'),
        ),
      ),
      Labeled(
        label: 'Harvest',
        child: TextField(
          controller: f.harvest,
          decoration: const InputDecoration(hintText: '2024/25'),
        ),
      ),
      if (showPercent)
        Labeled(
          label: 'Share of the blend',
          child: TextFormField(
            controller: f.percent,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            decoration: const InputDecoration(hintText: '50', suffixText: '%'),
            validator: (v) {
              final n = int.tryParse(v?.trim() ?? '');
              if (n == null) return null;
              return (n < 1 || n > 100) ? 'Between 1 and 100' : null;
            },
          ),
        ),
    ]);
  }
}

/// One component of a blend, folded to a one-line summary
/// ("🇨🇴 Colombia · Huila · 60%") and opened to edit its details.
class OriginComponentCard extends StatelessWidget {
  const OriginComponentCard({
    super.key,
    required this.origin,
    required this.controllers,
    required this.onChangeCountry,
    required this.onRemove,
    this.initiallyExpanded = false,
  });
  final Origin origin;
  final OriginControllers controllers;
  final VoidCallback onChangeCountry;
  final VoidCallback onRemove;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final f = controllers;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          title: ListenableBuilder(
            listenable: Listenable.merge([f.region, f.percent]),
            builder: (context, _) => Text(
              [
                countryLabel(origin.countryCode),
                if (f.region.text.trim().isNotEmpty) f.region.text.trim(),
                if (f.percentValue != null) '${f.percentValue}%',
              ].join(' · '),
              style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          subtitle: ListenableBuilder(
            listenable: Listenable.merge([f.producer, f.altMin, f.altMax]),
            builder: (context, _) {
              final min = int.tryParse(f.altMin.text), max = int.tryParse(f.altMax.text);
              final line = [
                if (f.producer.text.trim().isNotEmpty) f.producer.text.trim(),
                ?formatAltitude(min ?? max, max ?? min),
              ].join(' · ');
              return line.isEmpty ? const SizedBox.shrink() : Text(line, style: t.bodySmall);
            },
          ),
          children: [
            Labeled(
              label: 'Country',
              trailing: InkWell(
                onTap: onRemove,
                child: Text('Remove', style: t.labelLarge?.copyWith(color: scheme.error)),
              ),
              child: PickerField(
                value: countryLabel(origin.countryCode),
                onTap: onChangeCountry,
              ),
            ),
            OriginDetailFields(controllers: f, showPercent: true),
          ],
        ),
      ),
    );
  }
}
