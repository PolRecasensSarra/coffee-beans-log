import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../domain/models.dart';
import '../common/form_scaffold.dart';
import '../edit/form_widgets.dart';

/// Add / edit a purchase of a coffee (full-screen form).
void showPurchaseSheet(BuildContext context,
    {required int coffeeId, Purchase? existing}) {
  pushFormPage<void>(context, (_) => PurchaseForm(coffeeId: coffeeId, existing: existing));
}

class PurchaseForm extends ConsumerStatefulWidget {
  const PurchaseForm({super.key, required this.coffeeId, this.existing});
  final int coffeeId;
  final Purchase? existing;

  @override
  ConsumerState<PurchaseForm> createState() => _PurchaseFormState();
}

class _PurchaseFormState extends ConsumerState<PurchaseForm> {
  // Work on a copy so cancelling never changes the original.
  late final Purchase p = widget.existing == null
      ? Purchase(coffeeId: widget.coffeeId, currency: ref.read(settingsProvider).currency)
      : Purchase.fromRow(widget.existing!.toRow());
  late final _price = TextEditingController(text: p.price?.toString() ?? '');
  late final _weight = TextEditingController(text: p.weightG?.toString() ?? '');
  late final _shop = TextEditingController(text: p.shop ?? '');
  late final _notes = TextEditingController(text: p.notes ?? '');
  late final String _initial;

  String _snapshot() => jsonEncode([
        p.date.millisecondsSinceEpoch,
        p.roastDate?.millisecondsSinceEpoch,
        p.openedDate?.millisecondsSinceEpoch,
        p.finishedDate?.millisecondsSinceEpoch,
        _price.text, _weight.text, _shop.text, _notes.text,
      ]);

  @override
  void initState() {
    super.initState();
    _initial = _snapshot();
  }

  @override
  void dispose() {
    for (final c in [_price, _weight, _shop, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime? initial) => showDatePicker(
        context: context,
        initialDate: initial ?? DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime.now().add(const Duration(days: 365)),
      );

  Future<void> _save() async {
    p.price = double.tryParse(_price.text.replaceAll(',', '.').trim());
    p.weightG = int.tryParse(_weight.text.trim());
    p.shop = _shop.text.trim().isEmpty ? null : _shop.text.trim();
    p.notes = _notes.text.trim().isEmpty ? null : _notes.text.trim();
    await ref.read(repositoryProvider).savePurchase(p);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete purchase?'),
        content: const Text('This purchase will be permanently deleted. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(repositoryProvider).deletePurchase(p.id!);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat.yMMMd();
    final shops = ref.watch(shopsProvider).value ?? const [];

    Widget dateTile(String label, DateTime? value, ValueChanged<DateTime?> set,
            {bool clearable = true}) =>
        Labeled(
          label: label,
          trailing: clearable && value != null
              ? InkWell(
                  onTap: () => setState(() => set(null)),
                  child: Text('Clear',
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(color: Theme.of(context).colorScheme.primary)),
                )
              : null,
          child: PickerField(
            value: value == null ? null : df.format(value),
            placeholder: 'Not set',
            onTap: () async {
              final d = await _pick(value);
              if (d != null) setState(() => set(d));
            },
          ),
        );

    return FormScaffold(
      title: widget.existing == null ? 'New purchase' : 'Edit purchase',
      onSave: _save,
      isDirty: () => _snapshot() != _initial,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          dateTile('Roast date', p.roastDate, (d) => p.roastDate = d),
          dateTile('Purchase date', p.date, (d) => p.date = d ?? p.date, clearable: false),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Labeled(
                  label: 'Price',
                  child: TextField(
                    controller: _price,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(suffixText: p.currency),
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
            ],
          ),
          Labeled(
            label: 'Shop',
            child: SuggestField(controller: _shop, suggestions: shops, label: ''),
          ),
          dateTile('Opened on', p.openedDate, (d) => p.openedDate = d),
          dateTile('Finished on', p.finishedDate, (d) => p.finishedDate = d),
          Labeled(label: 'Notes', child: TextField(controller: _notes)),
          if (widget.existing != null) DeleteButton(label: 'Delete purchase', onPressed: _delete),
        ],
      ),
    );
  }
}
