import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tikli/core/models/custom_list.dart';
import 'package:tikli/features/observation_list/bloc/observation_list_bloc.dart';
import 'package:tikli/features/observation_list/presentation/observation_list_screen.dart';
import 'package:tikli/shared/widgets/year_rollover_watcher.dart';

import '../helpers/observation_fakes.dart';

void main() {
  final newYearsEve = DateTime(2026, 12, 31, 23, 59);
  final newYearsDay = DateTime(2027, 1, 1);

  late DateTime now;
  late FakeObservationRepository repository;

  /// Shows the screen with one yearly observation made in 2026, and the
  /// custom lists [customLists].
  Future<void> pumpScreen(
    WidgetTester tester, {
    List<CustomList>? customLists,
  }) async {
    repository = FakeObservationRepository([
      testObservation('last-year', DateTime(2026, 5, 1)),
    ]);
    await tester.pumpWidget(
      BlocProvider(
        create:
            (_) => ObservationListBloc(
              observationRepository: repository,
              customListRepository: fakeCustomListRepository(
                customLists: customLists ?? [pihapinna, mokki],
              ),
              clock: () => now,
            )..add(const ObservationListSubscriptionRequested()),
        child: const YearRolloverWatcher(
          child: MaterialApp(home: ObservationListScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  int? dropdownYear(WidgetTester tester) {
    return tester
        .state<FormFieldState<int>>(find.byType(DropdownButtonFormField<int>))
        .value;
  }

  void expectEmptyList(WidgetTester tester, {required int year}) {
    expect(dropdownYear(tester), year);
    expect(find.text('Yhteensä: 0'), findsOneWidget);
    expect(find.text('Talitiainen'), findsNothing);
  }

  testWidgets('shows an empty current year after last year', (tester) async {
    now = newYearsDay;
    await pumpScreen(tester);

    expectEmptyList(tester, year: 2027);
  });

  testWidgets('opens a former list from the year dropdown', (tester) async {
    now = newYearsDay;
    await pumpScreen(tester);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2026').last);
    await tester.pumpAndSettle();

    expect(dropdownYear(tester), 2026);
    expect(find.text('Yhteensä: 1'), findsOneWidget);
    expect(find.text('Talitiainen'), findsOneWidget);
  });

  const listPicker = Key('observationListPicker');

  Future<void> openListPicker(WidgetTester tester) async {
    await tester.tap(find.byKey(listPicker));
    await tester.pumpAndSettle();
  }

  /// The name of the list the app bar dropdown shows.
  String? shownList(WidgetTester tester) {
    return tester
        .widget<DropdownButton<ObservationListChoice>>(find.byKey(listPicker))
        .value
        ?.label;
  }

  testWidgets('picks the list in the app bar instead of a heading', (
    tester,
  ) async {
    now = newYearsDay;
    await pumpScreen(tester);

    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byKey(listPicker),
      ),
      findsOneWidget,
    );
    expect(find.text('Vuodenpinnat'), findsOneWidget);
    expect(shownList(tester), 'Vuodenpinnat');
  });

  testWidgets('does not change the list on a sideways swipe', (tester) async {
    now = newYearsDay;
    await pumpScreen(tester);
    expect(find.byType(PageView), findsNothing);

    for (final dx in [-400.0, 400.0]) {
      await tester.drag(find.byType(Scaffold), Offset(dx, 0));
      await tester.pumpAndSettle();

      expect(shownList(tester), 'Vuodenpinnat');
      expect(dropdownYear(tester), 2027);
    }
  });

  testWidgets('fits a long list name in the app bar on a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final longList = CustomList(
      id: 'long',
      name: 'Kesämökin rantasaunan takapihan lintulauta',
      createdAt: DateTime(2022),
    );
    now = newYearsDay;
    await pumpScreen(tester, customLists: [longList]);

    await openListPicker(tester);
    await tester.tap(find.text(longList.name).last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(shownList(tester), longList.name);
  });

  testWidgets('shows the year picker only for Vuodenpinnat', (tester) async {
    now = newYearsDay;
    await pumpScreen(tester);
    expect(find.byType(DropdownButtonFormField<int>), findsOneWidget);

    for (final label in ['Elämänpinnat', 'Pihapinna', 'Vuodenpinnat']) {
      await openListPicker(tester);
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();

      expect(shownList(tester), label);
      expect(
        find.byType(DropdownButtonFormField<int>),
        label == 'Vuodenpinnat' ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets('floats the count over the list, which starts at the app bar', (
    tester,
  ) async {
    const listArea = Key('observationListArea');
    const badge = Key('observationCountBadge');
    now = newYearsDay;
    await pumpScreen(tester);

    // Vuodenpinnat: the year picker sits alone above the list.
    final yearPicker = tester.getRect(
      find.byType(DropdownButtonFormField<int>),
    );
    expect(
      tester.getTopLeft(find.byKey(listArea)).dy,
      greaterThanOrEqualTo(yearPicker.bottom),
    );

    for (final label in ['Elämänpinnat', 'Pihapinna']) {
      await openListPicker(tester);
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();

      final area = tester.getRect(find.byKey(listArea));
      expect(area.top, tester.getRect(find.byType(AppBar)).bottom);
      final count = tester.getRect(find.byKey(badge));
      expect(area.contains(count.topLeft), isTrue);
      expect(area.contains(count.bottomRight), isTrue);
      // Bottom right corner.
      expect(count.right, greaterThan(area.center.dx));
      expect(count.top, greaterThan(area.center.dy));
    }
  });

  testWidgets('keeps the count above the phone navigation buttons', (
    tester,
  ) async {
    const navigationBarHeight = 48.0;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: navigationBarHeight);
    addTearDown(tester.view.reset);
    now = newYearsDay;
    await pumpScreen(tester);

    final screenHeight = tester.view.physicalSize.height;
    expect(
      tester.getRect(find.byKey(const Key('observationCountBadge'))).bottom,
      lessThanOrEqualTo(screenHeight - navigationBarHeight - 16),
    );
  });

  testWidgets('offers every list in one dropdown, Vuodenpinnat first', (
    tester,
  ) async {
    now = newYearsDay;
    await pumpScreen(tester);
    expect(find.text('Vuodenpinnat'), findsOneWidget);

    await openListPicker(tester);

    // The open menu lists them top to bottom in this order.
    final tops = [
      for (final label in [
        'Vuodenpinnat',
        'Elämänpinnat',
        'Pihapinna',
        'Mökki',
      ])
        tester.getTopLeft(find.text(label).last).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(tops.toSet(), hasLength(4));
  });

  testWidgets('opens a custom list from the list dropdown', (tester) async {
    now = newYearsDay;
    await pumpScreen(tester);

    await openListPicker(tester);
    await tester.tap(find.text('Mökki').last);
    await tester.pumpAndSettle();

    expect(find.text('Mökki'), findsOneWidget);
    expect(shownList(tester), 'Mökki');
    expect(find.text('Yhteensä: 0'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<int>), findsNothing);
  });

  testWidgets('points to the form while there are no custom lists', (
    tester,
  ) async {
    now = newYearsDay;
    await pumpScreen(tester, customLists: const []);

    await openListPicker(tester);
    await tester.tap(find.text('Omat listat').last);
    await tester.pumpAndSettle();

    expect(
      find.text('Ei omia listoja. Lisää lista havaintolomakkeella.'),
      findsOneWidget,
    );
  });

  testWidgets('starts the new list when the app is resumed', (tester) async {
    now = newYearsEve;
    await pumpScreen(tester);
    expect(dropdownYear(tester), 2026);

    now = newYearsDay;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expectEmptyList(tester, year: 2027);
  });

  testWidgets('starts the new list while the app stays open', (tester) async {
    now = newYearsEve;
    await pumpScreen(tester);
    expect(dropdownYear(tester), 2026);

    now = newYearsDay;
    await tester.pump(YearRolloverWatcher.checkInterval);
    await tester.pumpAndSettle();

    expectEmptyList(tester, year: 2027);
  });

  group('list menu', () {
    const menuButton = Key('observationListMenu');
    const deleteItem = Key('observationListMenuDeleteList');

    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byKey(menuButton));
      await tester.pumpAndSettle();
    }

    Future<void> chooseDelete(WidgetTester tester) async {
      await openMenu(tester);
      await tester.tap(find.byKey(deleteItem));
      await tester.pumpAndSettle();
    }

    testWidgets('replaces the download icon with a menu', (tester) async {
      now = newYearsEve;
      await pumpScreen(tester);

      expect(find.byIcon(Icons.download_rounded), findsNothing);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byIcon(Icons.menu),
        ),
        findsOneWidget,
      );

      await openMenu(tester);

      expect(find.text('Tulosta .txt (Tekstitiedosto)'), findsOneWidget);
      expect(find.text('Tulosta .json (Varmuuskopio)'), findsOneWidget);
      expect(find.text('Poista lista'), findsOneWidget);
    });

    testWidgets('keeps the list when the delete is cancelled', (tester) async {
      now = newYearsEve;
      await pumpScreen(tester);

      await chooseDelete(tester);
      expect(
        find.text('Poistetaanko lista "Vuodenpinnat 2026"?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Peruuta'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(repository.getAll(), hasLength(1));
      expect(find.text('Yhteensä: 1'), findsOneWidget);
    });

    testWidgets('clears the shown year once confirmed', (tester) async {
      now = newYearsEve;
      await pumpScreen(tester);

      await chooseDelete(tester);
      await tester.tap(find.text('Poista'));
      await tester.pumpAndSettle();

      expect(repository.getAll(), isEmpty);
      expect(find.text('Yhteensä: 0'), findsOneWidget);
      expect(find.text('Lista "Vuodenpinnat 2026" poistettu'), findsOneWidget);
    });

    testWidgets('deletes a custom list once confirmed', (tester) async {
      now = newYearsDay;
      await pumpScreen(tester);
      await openListPicker(tester);
      await tester.tap(find.text('Mökki').last);
      await tester.pumpAndSettle();

      await chooseDelete(tester);
      expect(find.text('Poistetaanko lista "Mökki"?'), findsOneWidget);
      await tester.tap(find.text('Poista'));
      await tester.pumpAndSettle();

      expect(shownList(tester), 'Pihapinna');
      await openListPicker(tester);
      expect(find.text('Mökki'), findsNothing);
    });

    testWidgets('offers no delete for an empty yearly list', (tester) async {
      now = newYearsDay;
      await pumpScreen(tester);

      await openMenu(tester);

      expect(
        tester.widget<PopupMenuItem<Object?>>(find.byKey(deleteItem)).enabled,
        isFalse,
      );
      await tester.tap(find.byKey(deleteItem), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
