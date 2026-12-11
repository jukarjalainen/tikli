// Starts the real Tikli app for an end-to-end test: the real screens, blocs,
// repositories and SQLite database, with only the GPS, the place name lookup
// and the location permission faked.

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:tikli/app.dart';
import 'package:tikli/core/repositories/custom_list_repository.dart';
import 'package:tikli/core/repositories/observation_repository.dart';
import 'package:tikli/core/repositories/species_repository.dart';
import 'package:tikli/core/services/database_service.dart';
import 'package:tikli/core/services/desktop_database_setup.dart';

import 'fakes.dart';

/// The logical size and pixel ratio of the screen the tests run on.
const phoneSize = Size(412, 915);
const phonePixelRatio = 2.0;

/// A running app on a database file of its own, which starts empty.
class TikliHarness {
  TikliHarness._(this._tester, this._directory);

  final WidgetTester _tester;
  final Directory _directory;

  late DatabaseService _database;
  late ObservationRepository _observations;

  /// The observations as the app holds them, for checking what the screens
  /// cannot show, such as the exact position.
  ObservationRepository get observations => _observations;

  String get _databasePath => p.join(_directory.path, 'observations.db');

  /// Starts the app with an empty database. The database is deleted when the
  /// test ends.
  static Future<TikliHarness> start(WidgetTester tester) async {
    // A phone screen. The species list letter shortcuts overflow the default
    // 1280x720 Windows window.
    tester.view.physicalSize = phoneSize * phonePixelRatio;
    tester.view.devicePixelRatio = phonePixelRatio;
    addTearDown(tester.view.reset);

    setUpDesktopDatabase();
    final temp = await getTemporaryDirectory();
    final directory = await Directory(
      p.join(temp.path, 'tikli_e2e'),
    ).create(recursive: true).then((parent) => parent.createTemp('run_'));
    final harness = TikliHarness._(tester, directory);
    addTearDown(harness._dispose);
    await harness._launch();
    return harness;
  }

  /// Closes the app and starts it again on the same database, like a user
  /// reopening the app.
  Future<void> restart() async {
    await _close();
    await _launch();
  }

  Future<void> _launch() async {
    _database = DatabaseService(path: _databasePath);
    final species = SpeciesRepository();
    final geocoding = FakeReverseGeocodingService();
    _observations = ObservationRepository(
      speciesRepository: species,
      geocodingService: geocoding,
      databaseService: _database,
    );
    final customLists = CustomListRepository(databaseService: _database);
    await _tester.pumpWidget(
      TikliApp(
        // A new key, so a restart builds a new app instead of updating the
        // old one.
        key: UniqueKey(),
        observationRepository: _observations,
        speciesRepository: species,
        customListRepository: customLists,
        locationService: FakeLocationService(),
        reverseGeocodingService: geocoding,
        locationPermissionService: NoopLocationPermissionService(),
      ),
    );
    // The observation form takes the custom lists once, when it opens, so a
    // form opened before they have loaded has none. On a slow machine the
    // tests are quick enough for that; a person is not.
    await _pumpUntil(() => customLists.current != null);
  }

  Future<void> _pumpUntil(bool Function() condition) async {
    final end = DateTime.now().add(const Duration(seconds: 20));
    while (!condition()) {
      if (DateTime.now().isAfter(end)) {
        throw TestFailure('Timed out waiting for the custom lists to load');
      }
      await _tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Unmounts the app, which disposes its repositories, and closes the
  /// database.
  Future<void> _close() async {
    await _tester.pumpWidget(const SizedBox());
    await _tester.pump();
    await _database.close();
  }

  Future<void> _dispose() async {
    await _close();
    if (await _directory.exists()) {
      await _directory.delete(recursive: true);
    }
  }
}
