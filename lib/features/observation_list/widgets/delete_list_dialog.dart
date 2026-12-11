import 'package:flutter/material.dart';

/// Asks the user to confirm deleting a list.
///
/// A custom list is deleted with its observations ([keepsList] false). The
/// yearly and life lists stay, and only their observations are deleted
/// ([keepsList] true).
class DeleteListDialog extends StatelessWidget {
  const DeleteListDialog({
    super.key,
    required this.label,
    required this.observationCount,
    required this.keepsList,
  });

  static const confirmButtonKey = Key('deleteListConfirmButton');
  static const cancelButtonKey = Key('deleteListCancelButton');

  /// The list's name as the page shows it, e.g. "Vuodenpinnat 2026".
  final String label;
  final int observationCount;
  final bool keepsList;

  /// Shows the dialog. True when the user confirmed the delete.
  static Future<bool> show(
    BuildContext context, {
    required String label,
    required int observationCount,
    required bool keepsList,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (_) => DeleteListDialog(
            label: label,
            observationCount: observationCount,
            keepsList: keepsList,
          ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final message = StringBuffer(
      '$observationCount havaintoa poistetaan, myös kartalta. '
      'Toimintoa ei voi perua.',
    );
    if (keepsList) message.write(' Lista itse säilyy.');
    return AlertDialog(
      title: Text('Poistetaanko lista "$label"?'),
      content: Text(message.toString()),
      actions: [
        TextButton(
          key: cancelButtonKey,
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Peruuta'),
        ),
        FilledButton(
          key: confirmButtonKey,
          style: FilledButton.styleFrom(
            backgroundColor: colorScheme.error,
            foregroundColor: colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Poista'),
        ),
      ],
    );
  }
}
