import 'dart:convert';

import '../../../core/enums/observation_type.dart';
import '../../../core/models/custom_list.dart';
import '../../../core/models/observation.dart';

/// Builds the JSON backup of [observations] and [customLists].
String formatObservationsAsJson(
  List<Observation> observations, {
  List<CustomList> customLists = const [],
}) {
  return jsonEncode({
    'customLists': [for (final customList in customLists) customList.toMap()],
    'observations': [
      for (final observation in observations)
        {
          'id': observation.id,
          'speciesId': observation.species.id,
          // The storage key identifies the type when the backup is read.
          'type': observation.type.storageKey,
          'timestamp': observation.timestamp?.toIso8601String(),
          'latitude': observation.position?.latitude,
          'longitude': observation.position?.longitude,
          'municipality': observation.municipality,
          'customListId': observation.customListId,
        },
    ],
  });
}
