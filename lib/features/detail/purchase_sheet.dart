import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../edit/form_widgets.dart';
import '../../domain/models.dart';

/// Add / edit a purchase of a coffee.
void showPurchaseSheet(BuildContext context,
    {required int coffeeId, Purchase? existing}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => PurchaseForm(coffeeId: coffeeId, existing: existing),
  );
}

class PurchaseForm extends ConsumerStatefulWidget {
  const PurchaseForm({super.key, required this.coffeeId, this.existing});
  final int coffeeId;
  final Purchase? existing;

  @override
  ConsumerState<PurchaseForm> createState() => _PurchaseFormState();
}

class _PurchaseFormState extends ConsumerState<PurchaseForm> {
  late final Purchase p = widget.existing ??
      Purchase(coffeeId: widget.coffeeId, currency: ref.read(settingsProvider).currency);
  late final _price = TextEditingController(text: p.price?.toString() ?? '');
  late final _weight = TextEditingController(text: p.weightG?.toString() ?? '');
  late final _shop = TextEditingController(text: p.shop ?? '');
  late final _notes = TextEditingController(text: p.notes ?? '');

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

  @override
  Widget build(BuildContext context) {
    final df = DateFormat.yMMMd();
    final shops = ref.watch(shopsProvider).value ?? const [];
    final repo = ref.read(repositoryProvider);

    Widget dateTile(String label, DateTime? value, ValueChanged<DateTime?> set,
            {bool clearable = true}) =>
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event),
          title: Text(label),
          subtitle: Text(value == null ? 'Not set' : df.format(value)),
          trailing: clearable && value != null
              ? IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => set(null)))
              : null,
          onTap: () async {
            final d = await _pick(value);
            if (d != null) setState(() => set(d));
          },
        );

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.existing == null ? 'New purchase' : 'Edit purchase',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            dateTile('Purchase date', p.date, (d) => p.date = d ?? p.date, clearable: false),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _price,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Price', suffixText: p.currency),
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
              ],
            ),
            const SizedBox(height: 12),
            SuggestField(controller: _shop, suggestions: shops, label: 'Shop / where'),
            dateTile('Roast date', p.roastDate, (d) => p.roastDate = d),
            dateTile('Opened on', p.openedDate, (d) => p.openedDate = d),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                if (widget.existing != null)
                  TextButton(
                    onPressed: () async {
                      await repo.deletePurchase(p.id!);
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: const Text('Delete'),
                  ),
                const Spacer(),
                FilledButton(
                  onPressed: () async {
                    p.price = double.tryParse(_price.text.replaceAll(',', '.').trim());
                    p.weightG = int.tryParse(_weight.text.trim());
                    p.shop = _shop.text.trim().isEmpty ? null : _shop.text.trim();
                    p.notes = _notes.text.trim().isEmpty ? null : _notes.text.trim();
                    await repo.savePurchase(p);
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
