// End-to-end tests of the main flows of Tikli: picking species, saving
// observations of every type, and finding them on the lists and the map.
//
// They run the real app on a device with an empty database of their own:
//
//   flutter test integration_test -d windows
//
// Only the GPS, the place name lookup and the location permission are fake,
// see support/fakes.dart. The yearly list follows the real clock, so a test
// running over midnight on New Year's Eve may fail.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:tikli/core/enums/observation_type.dart';

import 'support/fakes.dart';
import 'support/test_app.dart';
import 'support/tikli_robot.dart';

/// Species on the species list.
const talitiainen = 'Talitiainen';
const tikli = 'Tikli';
const varis = 'Varis';
const sinitiainen = 'Sinitiainen';

/// A rarity: in the Rari suggestions, not on the species list.
const aavikkotasku = 'aavikkotasku';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // A tap that misses its target fails the test at once, instead of failing
  // it later in some confusing way.
  WidgetController.hitTestWarningShouldBeFatal = true;

  final thisYear = DateTime.now().year;

  /// Starts the app on an empty database and waits for the species list.
  Future<(TikliHarness, TikliRobot)> startApp(WidgetTester tester) async {
    final harness = await TikliHarness.start(tester);
    final robot = TikliRobot(tester);
    await robot.waitForSpeciesList();
    return (harness, robot);
  }

  /// Saves the species [names] picked from the list to the lists [types].
  Future<void> observe(
    TikliRobot robot,
    List<String> names, {
    Set<String> types = const {yearlyType},
    String? customList,
  }) async {
    await robot.selectSpecies(names);
    await robot.next();
    await robot.setTypes(types);
    if (customList != null) await robot.pickCustomList(customList);
    await robot.save();
  }

  /// Adds the custom lists [names] from the form, then leaves it unsaved.
  Future<void> addCustomLists(TikliRobot robot, List<String> names) async {
    await robot.selectSpecies([varis]);
    await robot.next();
    for (final name in names) {
      await robot.addCustomList(name);
    }
    await robot.cancelForm();
    // Leaving the form keeps the species picked.
    await robot.toggleSpecies(varis);
  }

  group('1. Picking species', () {
    testWidgets('from the species list', (tester) async {
      final (_, robot) = await startApp(tester);

      await robot.selectSpecies([talitiainen, tikli]);
      await robot.next();
      expect(robot.formSpecies, [talitiainen, tikli]);
      await robot.save();

      // Saving clears the selection.
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Seuraava'),
            )
            .onPressed,
        isNull,
      );
      await robot.openObservations();
      robot.expectListHolds([talitiainen, tikli]);
    });

    testWidgets('from the rarities', (tester) async {
      final (_, robot) = await startApp(tester);

      await robot.addRarity('aavik', suggestion: aavikkotasku);
      expect(robot.formSpecies, [aavikkotasku]);
      await robot.save();

      await robot.openObservations();
      robot.expectListHolds([aavikkotasku]);
    });

    testWidgets('from the species list and the rarities together', (
      tester,
    ) async {
      final (_, robot) = await startApp(tester);

      await robot.selectSpecies([talitiainen]);
      await robot.addRarity(aavikkotasku);
      expect(robot.formSpecies, [talitiainen, aavikkotasku]);
      await robot.save();

      await robot.openObservations();
      robot.expectListHolds([talitiainen, aavikkotasku]);
      await robot.showList(lifeList);
      robot.expectListHolds([talitiainen, aavikkotasku]);
    });

    testWidgets('a rarity typed with the name of a listed species', (
      tester,
    ) async {
      final (_, robot) = await startApp(tester);

      await robot.selectSpecies(['Alli']);
      await robot.addRarity('alli');
      // The listed species, not a second Alli.
      expect(robot.formSpecies, ['Alli']);
    });

    testWidgets('and removing one on the form', (tester) async {
      final (_, robot) = await startApp(tester);

      await robot.selectSpecies([talitiainen, tikli]);
      await robot.addRarity(aavikkotasku);
      await robot.removeSpecies(tikli);
      await robot.removeSpecies(aavikkotasku);
      expect(robot.formSpecies, [talitiainen]);
      await robot.save();

      await robot.openObservations();
      robot.expectListHolds([talitiainen]);
      robot.expectNotOnList(tikli);
      robot.expectNotOnList(aavikkotasku);
    });
  });

  group('2. Every observation type', () {
    testWidgets('a yearly observation is also a life observation', (
      tester,
    ) async {
      final (_, robot) = await startApp(tester);

      await robot.selectSpecies([talitiainen]);
      await robot.next();
      // The yearly list is ticked by default.
      expect(robot.isTypeChecked(yearlyType), isTrue);
      expect(robot.isTypeChecked(lifeType), isFalse);
      expect(robot.isTypeChecked(customType), isFalse);
      await robot.save();

      await robot.openObservations();
      robot.expectListHolds([talitiainen]);
      await robot.showList(lifeList);
      robot.expectListHolds([talitiainen]);
    });

    testWidgets('a life observation only', (tester) async {
      final (_, robot) = await startApp(tester);

      await observe(robot, [tikli], types: {lifeType});

      await robot.openObservations();
      robot.expectListHolds([]);
      await robot.showList(lifeList);
      robot.expectListHolds([tikli]);
    });

    testWidgets('a custom list observation is also a life observation', (
      tester,
    ) async {
      final (_, robot) = await startApp(tester);
      await addCustomLists(robot, ['Mökki']);

      await observe(robot, [varis], types: {customType}, customList: 'Mökki');

      await robot.openObservations();
      robot.expectListHolds([]);
      await robot.showList(lifeList);
      robot.expectListHolds([varis]);
      await robot.showList('Mökki');
      robot.expectListHolds([varis]);
    });

    testWidgets('on every list at once', (tester) async {
      final (_, robot) = await startApp(tester);
      await addCustomLists(robot, ['Mökki']);

      await observe(
        robot,
        [sinitiainen],
        types: {yearlyType, lifeType, customType},
        customList: 'Mökki',
      );

      await robot.openObservations();
      for (final list in [yearlyList, lifeList, 'Mökki']) {
        await robot.showList(list);
        robot.expectListHolds([sinitiainen]);
      }
    });

    // Each check gets a form of its own: after one error the form shows no
    // other error until it saves.
    for (final (name, setUp, message)
        in <(String, Future<void> Function(TikliRobot), String)>[
          (
            'on no list',
            (robot) => robot.setTypes({}),
            'Valitse vähintään yksi pinnatyyppi.',
          ),
          (
            'on a custom list without picking one',
            (robot) => robot.setTypes({customType}),
            'Valitse oma lista.',
          ),
          (
            'on the yearly list without a time',
            (robot) async {
              await robot.clearTime();
              expect(robot.formTime, 'Ei asetettu');
            },
            'Vuodenpinnat vaativat havaintoajan.',
          ),
        ]) {
      testWidgets('the form refuses an observation $name', (tester) async {
        final (harness, robot) = await startApp(tester);
        await robot.selectSpecies([talitiainen]);
        await robot.next();

        await setUp(robot);
        await robot.saveExpectingError(message);
        expect(harness.observations.getAll(), isEmpty);
      });
    }

    testWidgets('a species counts once however often it is saved', (
      tester,
    ) async {
      final (_, robot) = await startApp(tester);
      await addCustomLists(robot, ['Mökki']);

      for (var i = 0; i < 2; i++) {
        await observe(
          robot,
          [talitiainen],
          types: {yearlyType, customType},
          customList: 'Mökki',
        );
      }

      await robot.openObservations();
      for (final list in [yearlyList, lifeList, 'Mökki']) {
        await robot.showList(list);
        robot.expectListHolds([talitiainen]);
      }
    });
  });

  group('3. Changing the observation', () {
    testWidgets('location, by dragging the map', (tester) async {
      final (harness, robot) = await startApp(tester);
      await robot.selectSpecies([talitiainen]);
      await robot.next();
      expect(robot.formPlace, homeName);

      await robot.dragMap(const Offset(-200, 0), expectedPlace: elsewhereName);
      // The location button brings the map back, and dragging it away again.
      await robot.recenter(expectedPlace: homeName);
      await robot.dragMap(const Offset(-200, 0), expectedPlace: elsewhereName);
      await robot.save();

      final position = harness.observations.getAll().first.position!;
      expect(position, isNot(home));
      await robot.openObservations();
      robot.expectListHolds([talitiainen]);
      expect(robot.listItemDetail(talitiainen, elsewhereName), findsOneWidget);
    });

    // Issue #24: the form takes a dragged location a second after the map
    // stops. Saving before that must still save where the crosshair is.
    testWidgets('location, saved right after dragging the map', (tester) async {
      final (harness, robot) = await startApp(tester);
      await robot.selectSpecies([talitiainen]);
      await robot.next();
      expect(robot.formPlace, homeName);

      await robot.dragMapAndLetGo(const Offset(-200, 0));
      final crosshair = robot.crosshair;
      expect(
        const Distance()(crosshair, home),
        greaterThan(homeRadiusMeters),
        reason: 'the drag should move the crosshair away from home',
      );
      // The form has not taken the new location yet.
      expect(robot.formPlace, homeName);
      await robot.save();

      // The yearly observation and the life entry saved with it.
      final saved = harness.observations.getAll();
      expect(saved, hasLength(2));
      for (final observation in saved) {
        expect(
          const Distance()(observation.position!, crosshair),
          lessThan(1),
          reason:
              "${observation.type.name} saved at ${observation.position}, "
              "crosshair at $crosshair",
        );
        expect(observation.municipality, elsewhereName);
      }
      await robot.openObservations();
      expect(robot.listItemDetail(talitiainen, elsewhereName), findsOneWidget);
    });

    testWidgets('custom list', (tester) async {
      final (_, robot) = await startApp(tester);
      await addCustomLists(robot, ['Mökki', 'Pihapinna']);

      await robot.selectSpecies([tikli]);
      await robot.next();
      await robot.pickCustomList('Mökki');
      await robot.pickCustomList('Pihapinna');
      expect(robot.pickedCustomList, 'Pihapinna');
      // Picking a list ticks the custom list checkbox.
      expect(robot.isTypeChecked(customType), isTrue);
      await robot.setTypes({customType});
      await robot.save();

      // The next form offers the list saved to.
      await robot.selectSpecies([varis]);
      await robot.next();
      expect(robot.pickedCustomList, 'Pihapinna');
      await robot.cancelForm();
      await robot.toggleSpecies(varis);

      await robot.openObservations();
      await robot.showList('Pihapinna');
      robot.expectListHolds([tikli]);
      await robot.showList('Mökki');
      robot.expectListHolds([]);
    });

    testWidgets('time, to last year', (tester) async {
      final (_, robot) = await startApp(tester);
      final time = DateTime(thisYear - 1, 5, 15, 7, 30);

      await robot.selectSpecies([tikli]);
      await robot.next();
      await robot.setTime(time);
      expect(robot.formTime, TikliRobot.formatTime(time));
      await robot.save();

      await robot.openObservations();
      // This year's list is empty, last year's has the observation.
      robot.expectListHolds([]);
      await robot.showYear(thisYear - 1);
      robot.expectListHolds([tikli]);
      expect(
        robot.listItemDetail(tikli, TikliRobot.formatTime(time)),
        findsOneWidget,
      );
    });
  });

  group('4. The observation lists', () {
    testWidgets('keep every observation after a restart', (tester) async {
      final (harness, robot) = await startApp(tester);
      await addCustomLists(robot, ['Mökki']);
      await observe(robot, [talitiainen, tikli]);
      await observe(robot, [varis], types: {customType}, customList: 'Mökki');
      await robot.addRarity(aavikkotasku);
      await robot.setTypes({lifeType});
      await robot.save();

      await harness.restart();
      await robot.waitForSpeciesList();
      await robot.openObservations();

      robot.expectListHolds([talitiainen, tikli]);
      await robot.showList(lifeList);
      robot.expectListHolds([talitiainen, tikli, varis, aavikkotasku]);
      await robot.showList('Mökki');
      robot.expectListHolds([varis]);
    });
  });

  group('5. The observation map', () {
    testWidgets('shows the observations of the list open', (tester) async {
      final (_, robot) = await startApp(tester);
      await addCustomLists(robot, ['Mökki']);
      await observe(robot, [talitiainen, tikli]);
      await observe(robot, [sinitiainen], types: {lifeType});
      await observe(robot, [varis], types: {customType}, customList: 'Mökki');

      await robot.openObservations();
      await robot.openMap();
      expect(
        find.text('Havaintokartta · $yearlyList $thisYear'),
        findsOneWidget,
      );
      robot.expectOnMap([talitiainen, tikli]);
      robot.expectNotOnMap(sinitiainen);
      robot.expectNotOnMap(varis);

      // Both were seen at home, so one marker lists them.
      final sheet = await robot.openMarker(talitiainen);
      expect(
        find.descendant(of: sheet, matching: find.text('2 havaintoa')),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(10, 10));
      await robot.pumpUntilGone(sheet);
      await robot.closeMap();

      await robot.showList(lifeList);
      await robot.openMap();
      expect(find.text('Havaintokartta · $lifeList'), findsOneWidget);
      robot.expectOnMap([sinitiainen, talitiainen, tikli, varis]);
      await robot.closeMap();

      await robot.showList('Mökki');
      await robot.openMap();
      expect(find.text('Havaintokartta · Mökki'), findsOneWidget);
      robot.expectOnMap([varis]);
      robot.expectNotOnMap(talitiainen);
      robot.expectNotOnMap(sinitiainen);
    });
  });

  group('6. A new custom list', () {
    testWidgets('is added from the form and kept', (tester) async {
      final (harness, robot) = await startApp(tester);
      await robot.selectSpecies([varis]);
      await robot.next();

      // An empty name is refused.
      await robot.startAddingCustomList('  ');
      await robot.confirmCustomList();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Peruuta'));
      await robot.pumpUntilGone(find.byType(AlertDialog));

      await robot.addCustomList('Mökki');
      expect(robot.pickedCustomList, 'Mökki');
      expect(robot.isTypeChecked(customType), isTrue);

      // A taken name is refused.
      await robot.startAddingCustomList('mökki');
      await robot.confirmCustomList();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Peruuta'));
      await robot.pumpUntilGone(find.byType(AlertDialog));

      await robot.setTypes({customType});
      await robot.save();

      await robot.openObservations();
      expect(robot.listChoices, [yearlyList, lifeList, 'Mökki']);
      await robot.showList('Mökki');
      robot.expectListHolds([varis]);

      await harness.restart();
      await robot.waitForSpeciesList();
      await robot.selectSpecies([tikli]);
      await robot.next();
      expect(robot.pickedCustomList, 'Mökki');
    });
  });

  // Issue #25: "Poista lista" in the observations page's menu.
  group('7. Deleting a list', () {
    testWidgets('a custom list goes with its observations', (tester) async {
      final (harness, robot) = await startApp(tester);
      await addCustomLists(robot, ['Mökki', 'Pihapinna']);
      await observe(
        robot,
        [tikli],
        types: {customType},
        customList: 'Pihapinna',
      );
      await observe(robot, [varis], types: {customType}, customList: 'Mökki');

      await robot.openObservations();
      await robot.showList('Mökki');
      robot.expectListHolds([varis]);

      // "Peruuta" keeps the list.
      await robot.startDeletingShownList();
      expect(robot.deleteListQuestion, 'Poistetaanko lista "Mökki"?');
      await robot.cancelDeletingList();
      expect(robot.listChoices, [yearlyList, lifeList, 'Mökki', 'Pihapinna']);
      robot.expectListHolds([varis]);

      await robot.deleteShownList();
      await robot.waitForListChoices([yearlyList, lifeList, 'Pihapinna']);
      expect(
        harness.observations.getAll().where(
          (o) => o.type == ObservationType.custom,
        ),
        hasLength(1),
        reason: 'only the observation on Pihapinna should be left',
      );

      // The other custom list stays, and so do the life observations.
      await robot.showList('Pihapinna');
      robot.expectListHolds([tikli]);
      await robot.showList(lifeList);
      robot.expectListHolds([tikli, varis]);

      // The deleted list is gone from the form too, and after a restart.
      await robot.backToSpeciesList();
      await robot.selectSpecies([talitiainen]);
      await robot.next();
      expect(robot.pickedCustomList, isNull);
      await robot.cancelForm();
      await robot.toggleSpecies(talitiainen);

      await harness.restart();
      await robot.waitForSpeciesList();
      await robot.openObservations();
      expect(robot.listChoices, [yearlyList, lifeList, 'Pihapinna']);
    });

    testWidgets('the yearly list is emptied, and leaves the map', (
      tester,
    ) async {
      final (_, robot) = await startApp(tester);
      await robot.openObservations();
      // An empty yearly list has nothing to delete.
      expect(await robot.canDeleteShownList(), isFalse);
      await robot.backToSpeciesList();

      await observe(robot, [talitiainen, tikli]);
      await robot.openObservations();
      expect(await robot.canDeleteShownList(), isTrue);
      await robot.startDeletingShownList();
      expect(
        robot.deleteListQuestion,
        'Poistetaanko lista "$yearlyList $thisYear"?',
      );
      await robot.confirmDeletingList();
      await robot.waitForListCount(0);

      // The yearly list stays, empty, and its map has no observations.
      expect(robot.listChoices, contains(yearlyList));
      robot.expectListHolds([]);
      await robot.openMap();
      robot.expectNotOnMap(talitiainen);
      robot.expectNotOnMap(tikli);
      await robot.closeMap();

      // The life list keeps them, on the list and on the map.
      await robot.showList(lifeList);
      robot.expectListHolds([talitiainen, tikli]);
      await robot.openMap();
      robot.expectOnMap([talitiainen, tikli]);
    });
  });
}
