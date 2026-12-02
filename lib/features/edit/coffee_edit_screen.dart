import 'dart:io';

import 'dart:convert';

import 'package:flutter/material.dart';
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
    final roasters = ref.watch(roastersProvider).value ?? const [];
    final df = DateFormat.yMMMd();
    const gap = SizedBox(height: 12);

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
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 48),
          children: [
            if (widget.prefill != null && widget.prefill!.source != LookupSource.manual)
              Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.auto_awesome),
                  title: Text('Prefilled from ${widget.prefill!.source.label}'),
                  subtitle: Text(widget.prefill!.source == LookupSource.coffeeDb
                      ? 'Data by coffeeDB · review before saving'
                      : 'Review and complete the details'),
                ),
              ),
            // ------------------------------------------------------- photo
            const SizedBox(height: 8),
            Center(
              child: GestureDetector(
                onTap: _pickPhoto,
                child: Stack(
                  children: [
                    c.photoPath != null && File(c.photoPath!).existsSync()
                        ? CoffeeThumb(coffee: c, size: 140, radius: 20)
                        : widget.prefill?.imageUrl != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Image.network(widget.prefill!.imageUrl!,
                                    width: 140,
                                    height: 140,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        CoffeeThumb(coffee: c, size: 140, radius: 20)),
                              )
                            : CoffeeThumb(coffee: c, size: 140, radius: 20),
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: CircleAvatar(
                        radius: 18,
                        child: const Icon(Icons.photo_camera, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ------------------------------------------------------ basics
            const SectionLabel('Basics'),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Coffee name *'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            gap,
            SuggestField(
              controller: _roaster,
              suggestions: roasters,
              label: 'Roaster / brand',
            ),
            gap,
            TextField(
              controller: _barcode,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'Barcode', prefixIcon: Icon(Icons.qr_code_2)),
            ),
            gap,
            SegmentedButton<CoffeeForm>(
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
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Favourite'),
              value: c.isFavorite,
              onChanged: (v) => setState(() => c.isFavorite = v),
            ),

            // ------------------------------------------------------ origin
            const SectionLabel('Origin'),
            SegmentedButton<Composition>(
              segments: [
                for (final v in Composition.values) ButtonSegment(value: v, label: Text(v.label)),
              ],
              selected: {c.composition},
              onSelectionChanged: (s) => setState(() => c.composition = s.first),
            ),
            gap,
            for (var i = 0; i < c.origins.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          PickerField(
                            label: c.origins.length > 1 ? 'Origin country ${i + 1}' : 'Origin country',
                            value: '${countryByCode(c.origins[i].countryCode)?.flag ?? ''} '
                                '${countryName(c.origins[i].countryCode)}',
                            onTap: () async {
                              final code = await pickCountry(context);
                              if (code != null) setState(() => c.origins[i].countryCode = code);
                            },
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _regions[i],
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                                labelText: 'Region(s)', hintText: 'e.g. Huila, Nyeri'),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove origin',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () => setState(() {
                        c.origins.removeAt(i);
                        _regions.removeAt(i).dispose();
                      }),
                    ),
                  ],
                ),
              ),
            if (c.origins.isEmpty)
              PickerField(
                label: 'Origin country',
                placeholder: 'Choose a country',
                onTap: () => _addOrigin(c),
              )
            else
              OutlinedButton.icon(
                onPressed: () => _addOrigin(c),
                icon: const Icon(Icons.add_location_alt_outlined),
                label: const Text('Add another origin country'),
              ),
            gap,
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _altMin,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Altitude from', suffixText: 'm'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _altMax,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Altitude to', suffixText: 'm'),
                ),
              ),
            ]),
            gap,
            TextField(
              controller: _producer,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Producer / farm / cooperative'),
            ),
            gap,
            TextField(
              controller: _varieties,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                  labelText: 'Variety', hintText: 'e.g. Bourbon, Caturra, Geisha'),
            ),
            gap,
            TextField(
              controller: _harvest,
              decoration: const InputDecoration(labelText: 'Harvest', hintText: 'e.g. 2025/26'),
            ),

            // --------------------------------------------- roast & profile
            const SectionLabel('Roast & specialty'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Specialty coffee'),
              subtitle: const Text('Scored 80+ on the SCA scale'),
              value: c.isSpecialty,
              onChanged: (v) => setState(() => c.isSpecialty = v),
            ),
            TextFormField(
              controller: _sca,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'SCA score', hintText: '80 – 100'),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final d = double.tryParse(v.replaceAll(',', '.'));
                if (d == null || d < 0 || d > 100) return 'Enter a score between 0 and 100';
                return null;
              },
            ),
            gap,
            Text('Roast level', style: t.titleSmall),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final r in RoastLevel.values)
                ChoiceChip(
                  label: Text(r.label),
                  selected: c.roastLevel == r,
                  onSelected: (s) => setState(() => c.roastLevel = s ? r : null),
                ),
            ]),
            if (c.roastLevel != null) ...[
              const SizedBox(height: 8),
              RoastBar(level: c.roastLevel),
            ],
            gap,
            Text('Process', style: t.titleSmall),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final p in ProcessMethod.values)
                ChoiceChip(
                  label: Text(p.label),
                  selected: c.process == p,
                  onSelected: (s) => setState(() => c.process = s ? p : null),
                ),
            ]),
            gap,
            Text('Species', style: t.titleSmall),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final s in Species.values)
                ChoiceChip(
                  label: Text(s.label),
                  selected: c.species == s,
                  onSelected: (v) => setState(() => c.species = v ? s : null),
                ),
            ]),
            if (c.species == Species.arabicaRobusta) ...[
              gap,
              TextField(
                controller: _arabica,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Arabica percentage', suffixText: '%'),
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Decaf'),
              value: c.isDecaf,
              onChanged: (v) => setState(() => c.isDecaf = v),
            ),
            Text('Recommended for', style: t.titleSmall),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final b in BrewTarget.values)
                FilterChip(
                  label: Text(b.label),
                  selected: c.bestFor.contains(b),
                  onSelected: (s) =>
                      setState(() => s ? c.bestFor.add(b) : c.bestFor.remove(b)),
                ),
            ]),
            gap,
            Text("Roaster's tasting notes", style: t.titleSmall),
            const SizedBox(height: 6),
            TagEditor(
              tags: c.roasterNotes,
              onChanged: (v) => setState(() => c.roasterNotes = v),
            ),

            // ------------------------------------------------- my tasting
            const SectionLabel('My tasting'),
            Text('Rating', style: t.titleSmall),
            RatingInput(value: c.rating, onChanged: (v) => setState(() => c.rating = v)),
            gap,
            ScaleSlider(
                label: 'Acidity',
                value: c.acidity,
                onChanged: (v) => setState(() => c.acidity = v)),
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
            gap,
            Text('What does it smell like?', style: t.titleSmall),
            const SizedBox(height: 6),
            TagEditor(
              tags: c.aromaTags,
              addLabel: 'Add aromas',
              onChanged: (v) => setState(() => c.aromaTags = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _aromaNotes,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Aroma notes'),
            ),
            gap,
            Text('What does it taste like?', style: t.titleSmall),
            const SizedBox(height: 6),
            TagEditor(
              tags: c.flavorTags,
              addLabel: 'Add flavours',
              onChanged: (v) => setState(() => c.flavorTags = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _flavorNotes,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Flavour notes'),
            ),
            gap,
            TextField(
              controller: _personal,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Personal notes'),
            ),
            gap,
            Row(
              children: [
                const Expanded(child: Text('Would buy again?')),
                SegmentedButton<int>(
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
              ],
            ),

            // ------------------------------------------------- purchase
            if (_isNew) ...[
              const SectionLabel('Purchase'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Log this purchase'),
                value: _logPurchase,
                onChanged: (v) => setState(() => _logPurchase = v),
              ),
              if (_logPurchase) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event),
                  title: const Text('Purchase date'),
                  subtitle: Text(df.format(_purchaseDate)),
                  onTap: () async {
                    final d = await showDatePicker(
                        context: context,
                        initialDate: _purchaseDate,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now());
                    if (d != null) setState(() => _purchaseDate = d);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.local_fire_department_outlined),
                  title: const Text('Roast date'),
                  subtitle: Text(_roastDate == null ? 'Not set' : df.format(_roastDate!)),
                  onTap: () async {
                    final d = await showDatePicker(
                        context: context,
                        initialDate: _roastDate ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now());
                    if (d != null) setState(() => _roastDate = d);
                  },
                ),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                          labelText: 'Price',
                          suffixText: ref.watch(settingsProvider).currency),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _weight,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Weight', suffixText: 'g'),
                    ),
                  ),
                ]),
                gap,
                TextField(
                  controller: _shop,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Shop / where'),
                ),
              ],
            ],
            const SizedBox(height: 16),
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
