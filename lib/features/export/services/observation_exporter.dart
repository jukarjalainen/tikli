// Exports every observation into a file (TXT or JSON) and opens the system's
// share dialog for it.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/models/custom_list.dart';
import '../../../core/models/observation.dart';
import '../../../core/repositories/custom_list_repository.dart';
import '../../../core/repositories/observation_repository.dart';
import '../formatters/observation_json_formatter.dart';
import '../formatters/observation_text_formatter.dart';

class ObservationExporter {
  const ObservationExporter._();

  /// Shares every observation as readable text.
  static Future<void> exportText(BuildContext context) {
    final (observations, customLists) = _read(context);
    return _exportFile(
      context,
      formatObservationsAsText(observations, customLists: customLists),
      'tikli_havainnot.txt',
      'text/plain',
    );
  }

  /// Shares every observation and custom list as a JSON backup.
  static Future<void> exportJson(BuildContext context) {
    final (observations, customLists) = _read(context);
    return _exportFile(
      context,
      formatObservationsAsJson(observations, customLists: customLists),
      'tikli_backup.json',
      'application/json',
    );
  }

  static (List<Observation>, List<CustomList>) _read(BuildContext context) {
    final observations = context.read<ObservationRepository>().getAll();
    final customLists =
        context.read<CustomListRepository>().current?.lists ??
        const <CustomList>[];
    return (observations, customLists);
  }

  /// Saves [content] to a temporary file and shares it with the system's
  /// share dialog.
  static Future<void> _exportFile(
    BuildContext context,
    String content,
    String fileName,
    String mimeType,
  ) async {
    try {
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/$fileName');
      await file.writeAsString(content);
      await Share.shareXFiles([
        XFile(file.path, mimeType: mimeType),
      ], text: 'Tässä Tikli-sovelluksen havaintoni!');
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Virhe viennissä: $e')));
      }
    }
  }
}
