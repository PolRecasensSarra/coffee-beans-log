
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers.dart';
import '../../domain/enums.dart';
import '../common/widgets.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = await ref.read(backupServiceProvider).writeBackupFile(dir);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        subject: 'Coffee Beans Log backup',
      ));
    } catch (e) {
      if (context.mounted) showSnack(context, 'Export failed: $e');
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final picked = await FilePicker.pickFile(dialogTitle: 'Choose a backup file');
    if (picked == null || !context.mounted) return;
    final replace = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Import backup'),
        content: const Text(
            'Merge adds the coffees from the backup and skips the ones you already have (same name and roaster).\n\n'
            'Replace permanently deletes your current library and restores the backup. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Replace')),
          FilledButton(onPressed: () => Navigator.pop(d, false), child: const Text('Merge')),
        ],
      ),
    );
    if (replace == null || !context.mounted) return;
    try {
      final bytes = await picked.readAsBytes();
      final n = await ref.read(backupServiceProvider).restore(bytes, replace: replace);
      if (context.mounted) showSnack(context, 'Imported $n coffees');
    } on FormatException catch (e) {
      if (context.mounted) showSnack(context, e.message);
    } catch (e) {
      if (context.mounted) showSnack(context, 'Import failed: $e');
    }
  }

  Future<void> _editApiKey(BuildContext context, WidgetRef ref, String current) async {
    final ctrl = TextEditingController(text: current);
    final value = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('coffeeDB API key'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
                'Optional. Request a free non-commercial key at coffeedb.pro to search specialty coffee lots by name. '
                'The key is stored only on this phone.'),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(hintText: 'cdb_live_…'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, ''), child: const Text('Remove')),
          FilledButton(onPressed: () => Navigator.pop(d, ctrl.text), child: const Text('Save')),
        ],
      ),
    );
    if (value != null) await ref.read(settingsProvider.notifier).setCoffeeDbApiKey(value);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          const SectionLabel('Appearance'),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                  value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto)),
              ButtonSegment(
                  value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode)),
              ButtonSegment(
                  value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode)),
            ],
            selected: {s.themeMode},
            onSelectionChanged: (v) => notifier.setThemeMode(v.first),
          ),
          const SectionLabel("De'Longhi Magnifica Start"),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Expanded(child: Text('Grinder positions')),
                    Text('1 – ${s.grindMax}', style: Theme.of(context).textTheme.titleMedium),
                  ]),
                  Slider(
                    value: s.grindMax.toDouble(),
                    min: 5,
                    max: 20,
                    divisions: 15,
                    label: '${s.grindMax}',
                    onChanged: (v) => notifier.setGrindMax(v.round()),
                  ),
                  Text(
                    'The Magnifica Start grinder dial has ${MachineLimits.defaultGrindMax} positions (1 = finest). '
                    'Temperature and coffee amount use 3 levels.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SectionLabel('Purchases'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.euro),
            title: const Text('Currency'),
            trailing: DropdownButton<String>(
              value: s.currency,
              underline: const SizedBox.shrink(),
              items: const ['EUR', 'USD', 'GBP', 'CHF', 'MXN', 'COP', 'ARS', 'JPY']
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) {
                if (v != null) notifier.setCurrency(v);
              },
            ),
          ),
          const SectionLabel('Public databases'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.qr_code_scanner),
            title: const Text('Open Food Facts'),
            subtitle: const Text('Barcode and name lookup · free, open data (ODbL)'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.key_outlined),
            title: const Text('coffeeDB API key'),
            subtitle: Text(s.hasCoffeeDb
                ? 'Configured · specialty lot search enabled'
                : 'Not set · optional'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _editApiKey(context, ref, s.coffeeDbApiKey),
          ),
          const SectionLabel('Backup'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.upload_file),
            title: const Text('Export library'),
            subtitle: const Text('JSON file with photos · save it to Drive, email…'),
            onTap: () => _export(context, ref),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.download),
            title: const Text('Import backup'),
            subtitle: const Text('Merge or replace from a JSON backup'),
            onTap: () => _import(context, ref),
          ),
          const SectionLabel('About'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: const Text('Coffee Beans Log'),
            subtitle: Text(
                'Product data from Open Food Facts (openfoodfacts.org, ODbL). '
                'Specialty data by coffeeDB (coffeedb.pro).'),
            onTap: () => showLicensePage(context: context, applicationName: 'Coffee Beans Log'),
          ),
        ],
      ),
    );
  }
}
