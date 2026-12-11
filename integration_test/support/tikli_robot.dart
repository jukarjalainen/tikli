// The steps a user takes in Tikli, for the end-to-end tests to read like a
// story: pick species, fill in the observation form, look at the lists and the
// map. Each step waits until the app has caught up.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:tikli/features/observation_map/widgets/observation_cluster_marker.dart';
import 'package:tikli/features/observation_map/widgets/observation_cluster_sheet.dart';

/// Labels of the list checkboxes on the observation form.
const yearlyType = 'Vuodenpinna';
const lifeType = 'Elämänpinna';
const customType = 'Oma lista';

/// Names of the permanent lists on the observations page.
const yearlyList = 'Vuodenpinnat';
const lifeList = 'Elämänpinnat';

class TikliRobot {
  TikliRobot(this.tester);

  final WidgetTester tester;

  static const _timeout = Duration(seconds: 20);
  static final _formTimeFormat = DateFormat('d.M.yyyy HH:mm');

  // ---------------------------------------------------------------- waiting

  /// Pumps frames for [duration] of real time. Unlike pumpAndSettle this also
  /// ends on screens whose map keeps loading tiles.
  Future<void> pumpFor(Duration duration) async {
    final end = DateTime.now().add(duration);
    do {
      await tester.pump(const Duration(milliseconds: 50));
    } while (DateTime.now().isBefore(end));
  }

  /// Pumps frames until [finder] finds something.
  Future<void> pumpUntil(Finder finder, {Duration timeout = _timeout}) async {
    final end = DateTime.now().add(timeout);
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(end)) {
        throw TestFailure('Timed out after $timeout waiting for $finder');
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Pumps frames until [finder] finds nothing.
  Future<void> pumpUntilGone(
    Finder finder, {
    Duration timeout = _timeout,
  }) async {
    final end = DateTime.now().add(timeout);
    while (finder.evaluate().isNotEmpty) {
      if (DateTime.now().isAfter(end)) {
        throw TestFailure('Timed out after $timeout waiting for $finder to go');
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Waits for a page transition to end. Taps during one miss their target.
  Future<void> _finishTransition() =>
      pumpFor(const Duration(milliseconds: 700));

  Future<void> _tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await pumpFor(const Duration(milliseconds: 300));
  }

  // ------------------------------------------------------- species list page

  Finder get _speciesListTitle => find.text('Valitse lajit');

  /// Waits for the species list the app opens on.
  Future<void> waitForSpeciesList() async {
    await pumpUntil(_speciesListTitle);
    // The first species, once the list has loaded.
    await pumpUntil(find.text('Alli').hitTestable());
  }

  Finder get _speciesScrollable =>
      find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;

  /// Taps [name] on the species list, scrolling it into view first.
  Future<void> toggleSpecies(String name) async {
    tester.state<ScrollableState>(_speciesScrollable).position.jumpTo(0);
    await tester.pump();
    final item = find.text(name);
    await tester.scrollUntilVisible(
      item,
      400,
      scrollable: _speciesScrollable,
      maxScrolls: 100,
    );
    await _tap(item);
  }

  /// Picks each of [names] on the species list.
  Future<void> selectSpecies(List<String> names) async {
    for (final name in names) {
      await toggleSpecies(name);
    }
  }

  /// Presses "Seuraava" and waits for the observation form.
  Future<void> next() async {
    await _tap(find.text('Seuraava'));
    await waitForForm();
  }

  /// Adds a rarity through the "Rari" dialog by typing [text]. With
  /// [suggestion], taps that suggestion before adding. Waits for the form.
  Future<void> addRarity(String text, {String? suggestion}) async {
    await _tap(find.text('Rari'));
    final dialog = find.byType(Dialog);
    final field = find.descendant(of: dialog, matching: find.byType(TextField));
    await pumpUntil(field);
    await tester.enterText(field, text);
    await pumpFor(const Duration(milliseconds: 300));
    if (suggestion != null) {
      await _tap(
        find.descendant(
          of: dialog,
          matching: find.widgetWithText(ListTile, suggestion),
        ),
      );
    }
    await _tap(find.descendant(of: dialog, matching: find.text('Lisää')));
    await waitForForm();
  }

  /// Opens the observations page from the species list.
  Future<void> openObservations() async {
    await _tap(find.byTooltip('Siirry pinnoihin'));
    await pumpUntil(_listPicker);
    await _finishTransition();
    await pumpFor(const Duration(milliseconds: 300));
  }

  // -------------------------------------------------------- observation form

  /// Waits for the form and its map at the location the GPS found.
  Future<void> waitForForm() async {
    await pumpUntil(find.text('Lisaa havainto'));
    await pumpUntil(find.byType(FlutterMap));
    await pumpUntil(find.textContaining('Kunta: '));
    await _finishTransition();
  }

  /// The chip of the species [name] on the form.
  Finder chip(String name) => find.widgetWithText(Chip, name);

  /// Every species on the form, in order.
  List<String> get formSpecies => [
    for (final element in find.byType(Chip).evaluate())
      ((element.widget as Chip).label as Text).data!,
  ];

  /// Removes the species [name] from the form with the red cross on its chip.
  Future<void> removeSpecies(String name) async {
    final stack = find.ancestor(of: chip(name), matching: find.byType(Stack));
    await _tap(
      find.descendant(of: stack.first, matching: find.byIcon(Icons.close)),
    );
  }

  Finder _typeTile(String label) =>
      find.widgetWithText(CheckboxListTile, label);

  /// Whether the list checkbox [label] is ticked.
  bool isTypeChecked(String label) =>
      tester.widget<CheckboxListTile>(_typeTile(label)).value ?? false;

  /// Ticks exactly the list checkboxes in [labels].
  Future<void> setTypes(Set<String> labels) async {
    for (final label in const [yearlyType, lifeType, customType]) {
      if (isTypeChecked(label) != labels.contains(label)) {
        // Tapped on the checkbox: the custom list row has a dropdown in the
        // middle.
        await _tap(
          find.descendant(
            of: _typeTile(label),
            matching: find.byType(Checkbox),
          ),
        );
      }
    }
  }

  Finder get _customListPicker => find.byKey(const Key('customListPicker'));

  /// The custom list picked on the form, or null.
  String? get pickedCustomList {
    final dropdown = tester.widget<DropdownButton<String>>(_customListPicker);
    final value = dropdown.value;
    if (value == null) return null;
    final item = dropdown.items!.firstWhere((item) => item.value == value);
    return ((item.child as Text).data)!;
  }

  /// Picks the custom list [name] on the form.
  Future<void> pickCustomList(String name) async {
    await _tap(_customListPicker);
    await _tap(find.text(name).last);
  }

  /// Opens "Lisää uusi" on the form and types [name], without confirming.
  Future<void> startAddingCustomList(String name) async {
    await _tap(_customListPicker);
    await _tap(find.text('Lisää uusi').last);
    final field = find.byKey(const Key('customListNameField'));
    await pumpUntil(field);
    await tester.enterText(field, name);
    await tester.pump();
  }

  /// Presses "Lisää" in the new list dialog.
  Future<void> confirmCustomList() async {
    await _tap(find.widgetWithText(FilledButton, 'Lisää'));
  }

  /// Adds the custom list [name] from the form, which also picks it.
  Future<void> addCustomList(String name) async {
    await startAddingCustomList(name);
    await confirmCustomList();
    await pumpUntilGone(find.byType(AlertDialog));
    await pumpFor(const Duration(milliseconds: 300));
  }

  /// The observation time the form shows.
  String get formTime {
    final tile = find.widgetWithText(ListTile, 'Havaintoaika');
    final subtitle = tester.widget<ListTile>(tile).subtitle! as Text;
    return subtitle.data!;
  }

  /// The form text for [time].
  static String formatTime(DateTime time) => _formTimeFormat.format(time);

  /// Sets the observation time with the date and time pickers, typing the
  /// values in their input modes.
  Future<void> setTime(DateTime time) async {
    await _tap(find.text('Havaintoaika'));

    final datePicker = find.byType(DatePickerDialog);
    await pumpUntil(datePicker);
    await _tap(find.byTooltip('Switch to input'));
    final localizations = MaterialLocalizations.of(tester.element(datePicker));
    await tester.enterText(
      find.descendant(of: datePicker, matching: find.byType(TextField)),
      localizations.formatCompactDate(time),
    );
    await _tap(find.descendant(of: datePicker, matching: find.text('OK')));

    final timePicker = find.byType(TimePickerDialog);
    await pumpUntil(timePicker);
    await _tap(find.byTooltip('Switch to text input mode'));
    var hour = time.hour;
    final dayPeriod = find.descendant(
      of: timePicker,
      matching: find.text(time.hour < 12 ? 'AM' : 'PM'),
    );
    if (dayPeriod.evaluate().isNotEmpty) {
      // A 12-hour clock.
      await _tap(dayPeriod);
      hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    }
    final fields = find.descendant(
      of: timePicker,
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), '$hour');
    await tester.enterText(
      fields.at(1),
      time.minute.toString().padLeft(2, '0'),
    );
    await _tap(find.descendant(of: timePicker, matching: find.text('OK')));
    await pumpUntilGone(timePicker);
  }

  /// Clears the observation time with the trash can button.
  Future<void> clearTime() async {
    await _tap(find.byTooltip('Tyhjennä'));
  }

  /// The place name the form shows under the map.
  String? get formPlace {
    final text = find.textContaining('Kunta: ');
    if (text.evaluate().isEmpty) return null;
    return tester.widget<Text>(text).data!.substring('Kunta: '.length);
  }

  /// Drags the form map by [offset] and waits until the form takes the new
  /// location, which it does a second after the map stops.
  Future<void> dragMap(Offset offset, {required String expectedPlace}) async {
    final map = find.byType(FlutterMap);
    await tester.ensureVisible(map);
    await tester.pump();
    await tester.timedDrag(map, offset, const Duration(milliseconds: 600));
    await pumpUntil(find.text('Kunta: $expectedPlace'));
  }

  /// Drags the form map by [offset] and lets go, without waiting for the form
  /// to take the new location. The finger stands still before it lifts, so
  /// the map does not fling on after the drag.
  Future<void> dragMapAndLetGo(Offset offset) async {
    final map = find.byType(FlutterMap);
    await tester.ensureVisible(map);
    await tester.pump();
    final start = tester.getCenter(map);
    final gesture = await tester.startGesture(start);
    const steps = 10;
    for (var i = 1; i <= steps; i++) {
      await gesture.moveTo(start + offset * (i / steps));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pump();
  }

  /// Where the crosshair in the middle of the form map points.
  LatLng get crosshair =>
      tester
          .widget<FlutterMap>(find.byType(FlutterMap))
          .mapController!
          .camera
          .center;

  /// Moves the form map back to the current location.
  Future<void> recenter({required String expectedPlace}) async {
    await _tap(find.byTooltip('Oma sijainti'));
    await pumpUntil(find.text('Kunta: $expectedPlace'));
  }

  /// Saves the observation and waits until the app is back on the species
  /// list.
  Future<void> save() async {
    await _tap(find.text('Tallenna'));
    await pumpUntil(find.text('Havainto tallennettu'));
    await pumpUntil(_speciesListTitle.hitTestable());
    await _finishTransition();
    await _dismissSnackBars();
  }

  /// Tries to save and expects the form to refuse with [message].
  Future<void> saveExpectingError(String message) async {
    await _tap(find.text('Tallenna'));
    await pumpUntil(find.text(message));
    expect(find.text('Lisaa havainto'), findsOneWidget);
    await _dismissSnackBars();
  }

  /// Takes away the snackbars at once, so they do not cover the next steps.
  Future<void> _dismissSnackBars() async {
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
        .clearSnackBars();
    await pumpFor(const Duration(milliseconds: 300));
  }

  /// Leaves the form without saving.
  Future<void> cancelForm() async {
    await tester.pageBack();
    await pumpUntil(_speciesListTitle.hitTestable());
    await _finishTransition();
  }

  // ------------------------------------------------------- observations page

  Finder get _listPicker => find.byKey(const Key('observationListPicker'));
  Finder get _listArea => find.byKey(const Key('observationListArea'));

  /// Shows the list [name] on the observations page: a permanent list or a
  /// custom list.
  Future<void> showList(String name) async {
    await _tap(_listPicker);
    await _tap(find.text(name).last);
  }

  /// The names of the lists the observations page offers.
  List<String> get listChoices {
    final dropdown = tester.widget<DropdownButton<Object?>>(_listPicker);
    return [for (final item in dropdown.items!) ((item.child as Text).data)!];
  }

  /// Shows the yearly list of [year].
  Future<void> showYear(int year) async {
    await _tap(find.byType(DropdownButtonFormField<int>));
    await _tap(find.text('$year').last);
  }

  /// Expects the open list to hold exactly [species].
  void expectListHolds(List<String> species) {
    for (final name in species) {
      expect(
        find.descendant(of: _listArea, matching: find.text(name)),
        findsOneWidget,
        reason: '$name should be on the list once',
      );
    }
    expect(
      find.descendant(
        of: _listArea,
        matching: find.text('Yhteensä: ${species.length}'),
      ),
      findsOneWidget,
    );
  }

  /// Expects [name] not to be on the open list.
  void expectNotOnList(String name) {
    expect(
      find.descendant(of: _listArea, matching: find.text(name)),
      findsNothing,
    );
  }

  /// The place and time line of [species] on the open list.
  Finder listItemDetail(String species, String text) => find.descendant(
    of: find.ancestor(of: find.text(species), matching: find.byType(ListTile)),
    matching: find.text(text),
  );

  Finder get _listMenu => find.byKey(const Key('observationListMenu'));
  Finder get _deleteListItem =>
      find.byKey(const Key('observationListMenuDeleteList'));
  Finder get _deleteListDialog => find.byType(AlertDialog);

  /// Whether the page's menu offers to delete the open list. Opens the menu
  /// and closes it again.
  Future<bool> canDeleteShownList() async {
    await _tap(_listMenu);
    await pumpUntil(_deleteListItem);
    final enabled =
        tester.widget<PopupMenuItem<Object?>>(_deleteListItem).enabled;
    // Tapping outside the menu closes it.
    await tester.tapAt(const Offset(10, 300));
    await pumpUntilGone(_deleteListItem);
    await pumpFor(const Duration(milliseconds: 300));
    return enabled;
  }

  /// Picks "Poista lista" from the page's menu and waits for the dialog that
  /// asks to confirm it.
  Future<void> startDeletingShownList() async {
    await _tap(_listMenu);
    await pumpUntil(_deleteListItem);
    await _tap(_deleteListItem);
    await pumpUntil(_deleteListDialog);
  }

  /// The question the delete dialog asks.
  String get deleteListQuestion =>
      tester
          .widget<Text>(
            find.descendant(
              of: _deleteListDialog,
              matching: find.textContaining('Poistetaanko lista'),
            ),
          )
          .data!;

  /// Confirms the delete and waits for the page to tell it is done.
  Future<void> confirmDeletingList() async {
    await _tap(find.byKey(const Key('deleteListConfirmButton')));
    await pumpUntilGone(_deleteListDialog);
    await pumpUntil(find.textContaining('poistettu'));
    await _dismissSnackBars();
  }

  /// Answers the delete dialog with "Peruuta".
  Future<void> cancelDeletingList() async {
    await _tap(find.byKey(const Key('deleteListCancelButton')));
    await pumpUntilGone(_deleteListDialog);
  }

  /// Waits until the observations page offers exactly the lists [names]. The
  /// page tells a delete is done before the database is, so wait for this.
  Future<void> waitForListChoices(List<String> names) async {
    final end = DateTime.now().add(_timeout);
    while (!listEquals(listChoices, names)) {
      if (DateTime.now().isAfter(end)) {
        throw TestFailure(
          'Timed out waiting for the lists $names, '
          'the page offers $listChoices',
        );
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Waits until the open list counts [count] species.
  Future<void> waitForListCount(int count) => pumpUntil(
    find.descendant(of: _listArea, matching: find.text('Yhteensä: $count')),
  );

  /// Deletes the list open on the observations page.
  Future<void> deleteShownList() async {
    await startDeletingShownList();
    await confirmDeletingList();
  }

  /// Goes from the observations page back to the species list.
  Future<void> backToSpeciesList() async {
    await _tap(find.byTooltip('Lisää havainto'));
    await pumpUntil(_speciesListTitle.hitTestable());
    await _finishTransition();
  }

  // --------------------------------------------------------- observation map

  /// Opens the map of the list open on the observations page.
  Future<void> openMap() async {
    await _tap(find.byIcon(Icons.map_outlined));
    await pumpUntil(find.textContaining('Havaintokartta · '));
    await _finishTransition();
  }

  Finder get _markers => find.byType(ObservationClusterMarker);

  /// Expects a marker that names every one of [species].
  void expectOnMap(List<String> species) {
    for (final name in species) {
      expect(
        find.descendant(of: _markers, matching: find.text(name)),
        findsOneWidget,
        reason: '$name should be on the map',
      );
    }
  }

  /// Expects no marker to name [name].
  void expectNotOnMap(String name) {
    expect(
      find.descendant(of: _markers, matching: find.text(name)),
      findsNothing,
    );
  }

  /// Taps the marker naming [species] and waits for the list of its
  /// observations.
  Future<Finder> openMarker(String species) async {
    await _tap(find.descendant(of: _markers, matching: find.text(species)));
    final sheet = find.byType(ObservationClusterSheet);
    await pumpUntil(sheet);
    return sheet;
  }

  /// Leaves the map for the observations page.
  Future<void> closeMap() async {
    await tester.pageBack();
    await pumpUntil(_listPicker.hitTestable());
    await _finishTransition();
  }
}
