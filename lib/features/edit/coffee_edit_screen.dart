import 'dart:io';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../data/photo_storage.dart';
import '../../data/remote/lookup_result.dart';
import '../../domain/countries.dart';
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../common/form_scaffold.dart';
import '../common/widgets.dart';
import 'form_widgets.dart';

/// Create (optionally prefilled from a lookup) or edit a coffee.
class CoffeeEditScreen extends ConsumerStatefulWidget {
  const CoffeeEditScreen({super.key, this.coffeeId, this.prefill});
  final int? coffeeId;
  final LookupResult? prefill;

  @override
  ConsumerState<CoffeeEditScreen> createState() => _CoffeeEditScreenState();
}

class _CoffeeEditScreenState extends ConsumerState<CoffeeEditScreen> {
  Coffee? _c;
  bool _saving = false;
  final _formKey = GlobalKey<FormState>();

  // Text fields
  final _name = TextEditingController();
  final _roaster = TextEditingController();
  final _barcode = TextEditingController();
  final _sca = TextEditingController();
  final _altMin = TextEditingController();
  final _altMax = TextEditingController();
  final _varieties = TextEditingController();
  final _producer = TextEditingController();
  final _harvest = TextEditingController();
  final _arabica = TextEditingController();
  final _aromaNotes = TextEditingController();
  final _flavorNotes = TextEditingController();
  final _personal = TextEditingController();
  final List<TextEditingController> _regions = [];

  // First purchase (new coffees only)
  final _price = TextEditingController();
  final _weight = TextEditingController();
  final _shop = TextEditingController();
  DateTime _purchaseDate = DateTime.now();
  DateTime? _roastDate;
  bool _logPurchase = true;

  String? _originalPhoto;

  /// Photos copied into app storage while this form is open. Any that do
  /// not end up on the saved coffee are deleted.
  final List<String> _sessionPhotos = [];
  bool _saved = false;

  bool get _isNew => widget.coffeeId == null;

  @override
  void initState() {
    super.initState();
    if (_isNew) {
      _load(widget.prefill?.coffee.copy() ?? Coffee());
      if (widget.prefill?.weightG != null) {
        _weight.text = '${widget.prefill!.weightG}';
      }
    } else {
      ref.read(repositoryProvider).getCoffee(widget.coffeeId!).then((c) {
        if (mounted && c != null) setState(() => _load(c.copy()));
      });
    }
  }

  void _load(Coffee c) {
    _c = c;
    _originalPhoto = c.photoPath;
    String s(Object? v) => v?.toString() ?? '';
    _name.text = c.name;
    _roaster.text = s(c.roaster);
    _barcode.text = s(c.barcode);
    _sca.text = c.scaScore == null ? '' : c.scaScore!.toString();
    _altMin.text = s(c.altitudeMin);
    _altMax.text = s(c.altitudeMax);
    _varieties.text = s(c.varieties);
    _producer.text = s(c.producer);
    _harvest.text = s(c.harvest);
    _arabica.text = s(c.arabicaPercent);
    _aromaNotes.text = s(c.aromaNotes);
    _flavorNotes.text = s(c.flavorNotes);
    _personal.text = s(c.personalNotes);
    _regions
      ..clear()
      ..addAll(c.origins.map((o) => TextEditingController(text: o.region ?? '')));
    _initial = _snapshot();
  }

  String? _initial;

  /// Everything the user can change, to detect unsaved edits.
  String _snapshot() {
    final c = _c;
    if (c == null) return '';
    final row = c.toRow()
      ..remove('created_at')
      ..remove('updated_at');
    return jsonEncode([
      row,
      [for (final o in c.origins) o.countryCode],
      [for (final r in _regions) r.text],
      for (final t in [
        _name, _roaster, _barcode, _sca, _altMin, _altMax, _varieties, _producer,
        _harvest, _arabica, _aromaNotes, _flavorNotes, _personal, _price, _weight, _shop,
      ])
        t.text,
      _purchaseDate.millisecondsSinceEpoch,
      _roastDate?.millisecondsSinceEpoch,
      _logPurchase,
    ]);
  }

  @override
  void dispose() {
    for (final c in [
      _name, _roaster, _barcode, _sca, _altMin, _altMax, _varieties, _producer,
      _harvest, _arabica, _aromaNotes, _flavorNotes, _personal, _price, _weight,
      _shop, ..._regions,
    ]) {
      c.dispose();
    }
    if (!_saved) {
      for (final p in _sessionPhotos) {
        PhotoStorage.delete(p);
      }
    }
    super.dispose();
  }

  String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  int? _int(TextEditingController c) => int.tryParse(c.text.trim());
  double? _double(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource?>(
      context: context,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(s, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(s, ImageSource.gallery),
          ),
          if (_c!.photoPath != null)
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Remove photo'),
              onTap: () {
                setState(() => _c!.photoPath = null);
                Navigator.pop(s);
              },
            ),
        ]),
      ),
    );
    if (source == null) return;
    final file = await ImagePicker()
        .pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    if (file == null) return;
    final stored = await PhotoStorage.importFile(file.path);
    _sessionPhotos.add(stored);
    if (!mounted) {
      await PhotoStorage.delete(stored);
      return;
    }
    setState(() => _c!.photoPath = stored);
  }

  Future<void> _delete() async {
    final c = _c!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete coffee?'),
        content: Text('"${c.name}" will be permanently deleted with its purchases and '
            'recipes. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final repo = ref.read(repositoryProvider);
    final router = GoRouter.of(context);
    final photo = _originalPhoto;
    _saved = true; // nothing to clean up: the coffee is going away
    // Leave the form and the coffee sheet first, so nothing flashes
    // "Coffee not found" while the data disappears.
    router.go('/');
    await repo.deleteCoffee(c.id!);
    await PhotoStorage.delete(photo);
    for (final p in _sessionPhotos) {
      await PhotoStorage.delete(p);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final c = _c!;
    setState(() => _saving = true);
    final repo = ref.read(repositoryProvider);

    c
      ..name = _name.text.trim()
      ..roaster = _text(_roaster)
      ..barcode = _text(_barcode)
      ..scaScore = _double(_sca)
      ..altitudeMin = _int(_altMin)
      ..altitudeMax = _int(_altMax)
      ..varieties = _text(_varieties)
      ..producer = _text(_producer)
      ..harvest = _text(_harvest)
      ..arabicaPercent = _int(_arabica)
      ..aromaNotes = _text(_aromaNotes)
      ..flavorNotes = _text(_flavorNotes)
      ..personalNotes = _text(_personal);
    for (var i = 0; i < c.origins.length; i++) {
      c.origins[i].region = _text(_regions[i]);
    }
    if (c.altitudeMin != null && c.altitudeMax == null) c.altitudeMax = c.altitudeMin;
    if (c.altitudeMax != null && c.altitudeMin == null) c.altitudeMin = c.altitudeMax;
    // 80+ SCA points is specialty by definition.
    if (c.scaScore != null && c.scaScore! >= 80) c.isSpecialty = true;

    // Download the public photo once, when the user did not pick one.
    final remote = widget.prefill?.imageUrl;
    if (_isNew && c.photoPath == null && remote != null) {
      c.photoPath = await PhotoStorage.download(remote);
    }

    final id = await repo.saveCoffee(c);
    _saved = true;
    if (!_isNew && _originalPhoto != null && _originalPhoto != c.photoPath) {
      await PhotoStorage.delete(_originalPhoto);
    }
    for (final p in _sessionPhotos) {
      if (p != c.photoPath) await PhotoStorage.delete(p);
    }
    if (_isNew && _logPurchase) {
      await repo.savePurchase(Purchase(
        coffeeId: id,
        date: _purchaseDate,
        price: _double(_price),
        weightG: _int(_weight),
        shop: _text(_shop),
        roastDate: _roastDate,
        currency: ref.read(settingsProvider).currency,
      ));
    }
    if (!mounted) return;
    if (_isNew) {
      context.pushReplacement('/coffee/$id');
    } else {
      context.pop();
    }
  }

  Future<void> _addOrigin(Coffee c) async {
    final code = await pickCountry(context);
    if (code == null) return;
    setState(() {
      c.origins.add(Origin(countryCode: code));
      _regions.add(TextEditingController());
      if (c.origins.length > 1) c.composition = Composition.blend;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    }
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final roasters = ref.watch(roastersProvider).value ?? const [];
    final df = DateFormat.yMMMd();
    final sca = _double(_sca);
    final scoredSpecialty = sca != null && sca >= 80;

    Widget dateField(DateTime? value, ValueChanged<DateTime> onPicked, {bool optional = true}) =>
        PickerField(
          value: value == null ? null : df.format(value),
          placeholder: optional ? 'Not set' : 'Choose',
          onTap: () async {
            final d = await showDatePicker(
                context: context,
                initialDate: value ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime.now());
            if (d != null) setState(() => onPicked(d));
          },
        );

    return FormScaffold(
      title: _isNew ? 'New coffee' : 'Edit coffee',
      onSave: _save,
      saving: _saving,
      // A new coffee prefilled from a lookup counts as "changed": leaving
      // would lose the imported data.
      isDirty: () =>
          (_isNew && widget.prefill != null && widget.prefill!.source != LookupSource.manual) ||
          _snapshot() != _initial,
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
          children: [
            if (widget.prefill != null && widget.prefill!.source != LookupSource.manual)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  color: scheme.secondaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.auto_awesome),
                    title: Text('Prefilled from ${widget.prefill!.source.label}'),
                    subtitle: Text(widget.prefill!.source == LookupSource.coffeeDb
                        ? 'Data by coffeeDB · review before saving'
                        : 'Review and complete the details'),
                  ),
                ),
              ),
            // ------------------------------------------------------- photo
            Center(
              child: GestureDetector(
                onTap: _pickPhoto,
                child: Stack(
                  children: [
                    c.photoPath != null && File(c.photoPath!).existsSync()
                        ? CoffeeThumb(coffee: c, size: 120, radius: 20)
                        : widget.prefill?.imageUrl != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Image.network(widget.prefill!.imageUrl!,
                                    width: 120,
                                    height: 120,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        CoffeeThumb(coffee: c, size: 120, radius: 20)),
                              )
                            : CoffeeThumb(coffee: c, size: 120, radius: 20),
                    const Positioned(
                      right: 6,
                      bottom: 6,
                      child: CircleAvatar(radius: 16, child: Icon(Icons.photo_camera, size: 16)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // ------------------------------------------------------ basics
            FormSection(title: 'Basics', icon: Icons.coffee_outlined, children: [
              Labeled(
                label: 'Name *',
                child: TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
              ),
              Labeled(
                label: 'Roaster / brand',
                child: SuggestField(controller: _roaster, suggestions: roasters, label: ''),
              ),
              Labeled(
                label: 'Barcode',
                child: TextField(
                  controller: _barcode,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.qr_code_2)),
                ),
              ),
              Labeled(
                label: 'Form',
                child: SegmentedButton<CoffeeForm>(
                  segments: [
                    for (final f in CoffeeForm.values)
                      ButtonSegment(
                          value: f,
                          label: Text(f.label),
                          icon: Icon(f == CoffeeForm.ground ? Icons.grain : Icons.coffee)),
                  ],
                  selected: {c.form},
                  onSelectionChanged: (s) => setState(() => c.form = s.first),
                ),
              ),
            ]),

            // ------------------------------------------------------ origin
            FormSection(title: 'Origin', icon: Icons.public, children: [
              Labeled(
                label: 'Composition',
                child: SegmentedButton<Composition>(
                  segments: [
                    for (final v in Composition.values) ButtonSegment(value: v, label: Text(v.label)),
                  ],
                  selected: {c.composition},
                  onSelectionChanged: (s) => setState(() => c.composition = s.first),
                ),
              ),
              for (var i = 0; i < c.origins.length; i++)
                Labeled(
                  label: c.origins.length > 1 ? 'Country ${i + 1}' : 'Country',
                  trailing: InkWell(
                    onTap: () => setState(() {
                      c.origins.removeAt(i);
                      _regions.removeAt(i).dispose();
                    }),
                    child: Text('Remove',
                        style: t.labelLarge?.copyWith(color: scheme.error)),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    PickerField(
                      value: '${countryByCode(c.origins[i].countryCode)?.flag ?? ''} '
                          '${countryName(c.origins[i].countryCode)}',
                      onTap: () async {
                        final code = await pickCountry(context);
                        if (code != null) setState(() => c.origins[i].countryCode = code);
                      },
                    ),
                    const SizedBox(height: 10),
                    Text('Region', style: t.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
                    const SizedBox(height: 4),
                    TextField(
                      controller: _regions[i],
                      textCapitalization: TextCapitalization.words,
                    ),
                  ]),
                ),
              if (c.origins.isEmpty)
                Labeled(
                  label: 'Country',
                  child: PickerField(placeholder: 'Choose a country', onTap: () => _addOrigin(c)),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: OutlinedButton.icon(
                    onPressed: () => _addOrigin(c),
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: const Text('Add another country'),
                  ),
                ),
              Labeled(
                label: 'Altitude (m)',
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _altMin,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(prefixText: 'From  '),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _altMax,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(prefixText: 'To  '),
                    ),
                  ),
                ]),
              ),
              Labeled(
                label: 'Producer / farm',
                child: TextField(
                  controller: _producer,
                  textCapitalization: TextCapitalization.words,
                ),
              ),
              Labeled(
                label: 'Variety',
                child: TextField(
                  controller: _varieties,
                  textCapitalization: TextCapitalization.words,
                ),
              ),
              Labeled(label: 'Harvest', child: TextField(controller: _harvest)),
            ]),

            // ------------------------------------------------ roast & profile
            FormSection(title: 'Roast & profile', icon: Icons.local_fire_department_outlined, children: [
              Labeled(
                label: 'SCA score',
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: TextFormField(
                      controller: _sca,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}([.,]\d{0,2})?')),
                      ],
                      onChanged: (_) => setState(() {}),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final d = double.tryParse(v.replaceAll(',', '.'));
                        if (d == null || d < 0 || d > 100) return 'Between 0 and 100';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Tooltip(
                      message: scoredSpecialty
                          ? '80+ points is specialty by definition'
                          : 'Specialty without a published score',
                      child: FilterChip(
                        // No check mark: the chip keeps the same width when
                        // toggled, so the score field never resizes.
                        showCheckmark: false,
                        avatar: Icon(
                          (scoredSpecialty || c.isSpecialty)
                              ? Icons.workspace_premium
                              : Icons.workspace_premium_outlined,
                          size: 18,
                        ),
                        label: const Text('Specialty'),
                        selected: scoredSpecialty || c.isSpecialty,
                        // Stays visibly selected (not greyed out) when the score
                        // makes it specialty; tapping then just explains why.
                        onSelected: (v) => scoredSpecialty
                            ? showSnack(context, 'A score of 80 or more is always specialty')
                            : setState(() => c.isSpecialty = v),
                      ),
                    ),
                  ),
                ]),
              ),
              Labeled(
                label: 'Roast level',
                child: SelectField<RoastLevel>(
                  title: 'Roast level',
                  values: RoastLevel.values,
                  selected: c.roastLevel,
                  labelOf: (r) => r.label,
                  onChanged: (r) => setState(() => c.roastLevel = r),
                ),
              ),
              Labeled(
                label: 'Process',
                child: SelectField<ProcessMethod>(
                  title: 'Process',
                  values: ProcessMethod.values,
                  selected: c.process,
                  labelOf: (p) => p.label,
                  onChanged: (p) => setState(() => c.process = p),
                ),
              ),
              Labeled(
                label: 'Species',
                child: SelectField<Species>(
                  title: 'Species',
                  values: Species.values,
                  selected: c.species,
                  labelOf: (s) => s.label,
                  onChanged: (s) => setState(() => c.species = s),
                ),
              ),
              if (c.species == Species.arabicaRobusta)
                Labeled(
                  label: 'Arabica %',
                  child: TextField(
                    controller: _arabica,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(suffixText: '%'),
                  ),
                ),
              Labeled(
                label: 'Recommended for',
                child: MultiSelectField<BrewTarget>(
                  title: 'Recommended for',
                  values: BrewTarget.values,
                  selected: c.bestFor,
                  labelOf: (b) => b.label,
                  onChanged: (v) => setState(() => c.bestFor = v),
                ),
              ),
              Labeled(
                label: 'Decaf',
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Switch(
                    value: c.isDecaf,
                    onChanged: (v) => setState(() => c.isDecaf = v),
                  ),
                ),
              ),
              Labeled(
                label: "Roaster's tasting notes",
                child: TagEditor(
                  tags: c.roasterNotes,
                  onChanged: (v) => setState(() => c.roasterNotes = v),
                ),
              ),
            ]),

            // ------------------------------------------------- my tasting
            FormSection(title: 'My tasting', icon: Icons.rate_review_outlined, children: [
              Labeled(
                label: 'Rating',
                child: RatingInput(value: c.rating, onChanged: (v) => setState(() => c.rating = v)),
              ),
              ScaleSlider(
                  label: 'Acidity', value: c.acidity, onChanged: (v) => setState(() => c.acidity = v)),
              ScaleSlider(
                  label: 'Body',
                  value: c.body,
                  low: 'Light',
                  high: 'Heavy',
                  onChanged: (v) => setState(() => c.body = v)),
              ScaleSlider(
                  label: 'Sweetness',
                  value: c.sweetness,
                  onChanged: (v) => setState(() => c.sweetness = v)),
              ScaleSlider(
                  label: 'Bitterness',
                  value: c.bitterness,
                  onChanged: (v) => setState(() => c.bitterness = v)),
              ScaleSlider(
                  label: 'Aftertaste',
                  value: c.aftertaste,
                  low: 'Short',
                  high: 'Long',
                  onChanged: (v) => setState(() => c.aftertaste = v)),
              const SizedBox(height: 10),
              Labeled(
                label: 'Aroma',
                child: TagEditor(
                  tags: c.aromaTags,
                  addLabel: 'Add aromas',
                  onChanged: (v) => setState(() => c.aromaTags = v),
                ),
              ),
              Labeled(
                label: 'Flavour',
                child: TagEditor(
                  tags: c.flavorTags,
                  addLabel: 'Add flavours',
                  onChanged: (v) => setState(() => c.flavorTags = v),
                ),
              ),
              Labeled(
                label: 'Would buy again?',
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 0, label: Text('–')),
                      ButtonSegment(value: 1, icon: Icon(Icons.thumb_up_outlined)),
                      ButtonSegment(value: 2, icon: Icon(Icons.thumb_down_outlined)),
                    ],
                    selected: {c.wouldBuyAgain == null ? 0 : (c.wouldBuyAgain! ? 1 : 2)},
                    onSelectionChanged: (s) => setState(() =>
                        c.wouldBuyAgain = s.first == 0 ? null : s.first == 1),
                  ),
                ),
              ),
            ]),

            // ------------------------------------------------- purchase
            if (_isNew)
              FormSection(title: 'This bag', icon: Icons.shopping_bag_outlined, children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Log this purchase'),
                  value: _logPurchase,
                  onChanged: (v) => setState(() => _logPurchase = v),
                ),
                if (_logPurchase) ...[
                  Labeled(
                    label: 'Roast date',
                    child: dateField(_roastDate, (d) => _roastDate = d),
                  ),
                  Labeled(
                    label: 'Purchase date',
                    child: dateField(_purchaseDate, (d) => _purchaseDate = d, optional: false),
                  ),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Labeled(
                        label: 'Price',
                        child: TextField(
                          controller: _price,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration:
                              InputDecoration(suffixText: ref.watch(settingsProvider).currency),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Labeled(
                        label: 'Weight',
                        child: TextField(
                          controller: _weight,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(suffixText: 'g'),
                        ),
                      ),
                    ),
                  ]),
                  Labeled(
                    label: 'Shop',
                    child: TextField(
                      controller: _shop,
                      textCapitalization: TextCapitalization.words,
                    ),
                  ),
                ],
              ]),
            Text(
              'After saving, add how you brew it (equipment, drink and settings) from the coffee sheet.',
              style: t.bodySmall,
            ),
            if (!_isNew) DeleteButton(label: 'Delete coffee', onPressed: _delete),
          ],
        ),
      ),
    );
  }
}
