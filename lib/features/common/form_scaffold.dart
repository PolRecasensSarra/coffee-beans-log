import 'package:flutter/material.dart';

/// Full-screen form layout used by every editor in the app:
///
///   ✕   Title                       [Save]
///
/// ✕ (or the system back gesture) cancels. When [isDirty] reports unsaved
/// changes the user is asked before they are discarded.
class FormScaffold extends StatelessWidget {
  const FormScaffold({
    super.key,
    required this.title,
    required this.body,
    required this.onSave,
    required this.isDirty,
    this.saving = false,
    this.saveLabel = 'Save',
    this.actions = const [],
  });

  final String title;
  final Widget body;
  final VoidCallback? onSave;
  final bool Function() isDirty;
  final bool saving;

  /// 'Save' persists; 'Done' for sub-forms whose parent saves later.
  final String saveLabel;

  /// Extra app-bar buttons shown before Save.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (!isDirty() || await confirmDiscard(context)) navigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Cancel',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(title),
          actions: [
            ...actions,
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                onPressed: saving ? null : onSave,
                child: saving
                    ? const SizedBox(
                        width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(saveLabel),
              ),
            ),
          ],
        ),
        body: body,
      ),
    );
  }
}

Future<bool> confirmDiscard(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Discard changes?'),
      content: const Text('Your changes have not been saved.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Keep editing')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Discard')),
      ],
    ),
  );
  return ok == true;
}

/// Opens a full-screen form above everything (including the bottom tabs).
Future<T?> pushFormPage<T>(BuildContext context, WidgetBuilder builder) =>
    Navigator.of(context, rootNavigator: true).push<T>(
      MaterialPageRoute(builder: builder, fullscreenDialog: true),
    );

/// Red, clearly separated destructive action placed at the end of a form.
class DeleteButton extends StatelessWidget {
  const DeleteButton({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: error,
          side: BorderSide(color: error.withValues(alpha: 0.5)),
          minimumSize: const Size.fromHeight(48),
        ),
        onPressed: onPressed,
        icon: const Icon(Icons.delete_outline),
        label: Text(label),
      ),
    );
  }
}
