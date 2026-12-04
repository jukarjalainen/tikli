import '../enums/observation_type.dart';
import '../models/custom_list.dart';
import '../models/observation.dart';

/// The id of the custom list the observation form preselects: the list whose
/// latest observation was made most recently, going by observation time.
///
/// Observations of lists that no longer exist are ignored. On a tie, and when
/// no list has observations yet, the list last saved to
/// ([CustomListsSnapshot.activeId]) is used.
String? defaultCustomListId(
  Iterable<Observation> observations,
  CustomListsSnapshot snapshot,
) {
  final listIds = {for (final list in snapshot.lists) list.id};
  String? latestId;
  DateTime? latestTime;
  for (final observation in observations) {
    final id = observation.customListId;
    final time = observation.timestamp;
    if (observation.type != ObservationType.custom ||
        id == null ||
        time == null ||
        !listIds.contains(id)) {
      continue;
    }
    final isLater = latestTime == null || time.isAfter(latestTime);
    final winsTie = time == latestTime && id == snapshot.activeId;
    if (isLater || winsTie) {
      latestId = id;
      latestTime = time;
    }
  }
  return latestId ?? snapshot.activeId;
}
