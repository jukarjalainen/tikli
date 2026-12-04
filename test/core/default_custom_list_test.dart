import 'package:flutter_test/flutter_test.dart';
import 'package:tikli/core/enums/observation_type.dart';
import 'package:tikli/core/models/custom_list.dart';
import 'package:tikli/core/utils/default_custom_list.dart';

import '../helpers/observation_fakes.dart';

void main() {
  CustomListsSnapshot snapshot({String? activeId = 'pihapinna'}) =>
      CustomListsSnapshot(lists: [pihapinna, mokki], activeId: activeId);

  test('picks the list with the most recent observation', () {
    final observations = [
      testObservation(
        'a',
        DateTime(2026, 6, 3),
        type: ObservationType.custom,
        customListId: 'pihapinna',
      ),
      testObservation(
        'b',
        DateTime(2026, 6, 5),
        type: ObservationType.custom,
        customListId: 'mokki',
      ),
      testObservation(
        'c',
        DateTime(2026, 6, 4),
        type: ObservationType.custom,
        customListId: 'pihapinna',
      ),
    ];

    expect(defaultCustomListId(observations, snapshot()), 'mokki');
  });

  test('goes by observation time, not the order of saving', () {
    final observations = [
      testObservation(
        'later',
        DateTime(2026, 6, 5),
        type: ObservationType.custom,
        customListId: 'pihapinna',
      ),
      testObservation(
        'saved last, observed earlier',
        DateTime(2025, 7, 1),
        type: ObservationType.custom,
        customListId: 'mokki',
      ),
    ];

    expect(
      defaultCustomListId(observations, snapshot(activeId: 'mokki')),
      'pihapinna',
    );
  });

  test('ignores yearly and life observations', () {
    final observations = [
      testObservation(
        'custom',
        DateTime(2026, 6, 1),
        type: ObservationType.custom,
        customListId: 'mokki',
      ),
      testObservation('yearly', DateTime(2026, 6, 9)),
      testObservation('life', DateTime(2026, 6, 9), type: ObservationType.life),
    ];

    expect(defaultCustomListId(observations, snapshot()), 'mokki');
  });

  test('ignores observations of lists that no longer exist', () {
    final observations = [
      testObservation(
        'gone',
        DateTime(2026, 6, 9),
        type: ObservationType.custom,
        customListId: 'removed',
      ),
      testObservation(
        'kept',
        DateTime(2026, 6, 1),
        type: ObservationType.custom,
        customListId: 'mokki',
      ),
    ];

    expect(defaultCustomListId(observations, snapshot()), 'mokki');
  });

  test('a tie goes to the list last saved to', () {
    final time = DateTime(2026, 6, 1);
    final observations = [
      testObservation(
        'a',
        time,
        type: ObservationType.custom,
        customListId: 'mokki',
      ),
      testObservation(
        'b',
        time,
        type: ObservationType.custom,
        customListId: 'pihapinna',
      ),
      testObservation(
        'c',
        time,
        type: ObservationType.custom,
        customListId: 'mokki',
      ),
    ];

    expect(defaultCustomListId(observations, snapshot()), 'pihapinna');
    expect(
      defaultCustomListId(observations, snapshot(activeId: 'mokki')),
      'mokki',
    );
  });

  test('falls back to the list last saved to without observations', () {
    expect(defaultCustomListId(const [], snapshot()), 'pihapinna');
    expect(defaultCustomListId(const [], snapshot(activeId: null)), isNull);
  });
}
