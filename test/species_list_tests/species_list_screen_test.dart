import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tikli/core/constants/app_routes.dart';
import 'package:tikli/core/models/species.dart';
import 'package:tikli/core/repositories/species_repository.dart';
import 'package:tikli/core/services/all_birds_service.dart';
import 'package:tikli/features/observation_list/bloc/observation_list_bloc.dart';
import 'package:tikli/features/species_list/bloc/species_list_bloc.dart';
import 'package:tikli/features/species_list/presentation/species_list_screen.dart';

import '../helpers/observation_fakes.dart';

const _homotiainen = Species(id: 'homotiainen', commonName: 'Hömötiainen');

class _FakeSpeciesRepository extends Fake implements SpeciesRepository {
  @override
  Future<List<Species>> loadSpecies() async => const [
    _homotiainen,
    talitiainen,
    tikli,
  ];
}

void main() {
  /// The species the screen opened the observation form with, or null if the
  /// form was not opened.
  List<Species>? formSpecies;

  setUp(() => formSpecies = null);

  /// Shows the species list with [selectedIds] already selected.
  Future<void> pumpScreen(
    WidgetTester tester, {
    required Set<String> selectedIds,
  }) async {
    // The letter shortcuts need a taller screen than the 800x600 default.
    tester.view.physicalSize = const Size(1800, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final speciesBloc = SpeciesListBloc(
      speciesRepository: _FakeSpeciesRepository(),
    )..add(const SpeciesListRequested());
    for (final id in selectedIds) {
      speciesBloc.add(SpeciesSelectionToggled(id));
    }
    addTearDown(speciesBloc.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: speciesBloc),
          // Created here so it closes when the screen goes away. Closing it in
          // tear-down instead never finishes: see observation_map_screen_test.
          BlocProvider(
            create:
                (_) => ObservationListBloc(
                  observationRepository: FakeObservationRepository(),
                  customListRepository: fakeCustomListRepository(),
                )..add(const ObservationListSubscriptionRequested()),
          ),
        ],
        child: MaterialApp(
          home: const SpeciesListScreen(),
          onGenerateRoute: (settings) {
            if (settings.name != AppRoutes.observationForm) {
              return null;
            }
            formSpecies = settings.arguments as List<Species>;
            return MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Lomake')),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> addRarity(WidgetTester tester, String name) async {
    // Read the bird names for the dialog's suggestions outside the fake clock:
    // asset reads in a widget test only finish in real time. The service
    // keeps them, so the dialog gets them at once.
    await tester.runAsync(AllBirdsService.loadAllBirds);
    await tester.tap(find.text('Rari'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), name);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lisää'));
    await tester.pumpAndSettle();
  }

  testWidgets('Rari opens the form with the selected species and the rarity', (
    tester,
  ) async {
    await pumpScreen(tester, selectedIds: {'talitiainen', 'homotiainen'});

    await addRarity(tester, 'Etelänsatakieli');

    expect(find.text('Lomake'), findsOneWidget);
    expect(formSpecies, [
      _homotiainen,
      talitiainen,
      Species.rare('Etelänsatakieli'),
    ]);
  });

  testWidgets('Rari does not add a selected species twice', (tester) async {
    await pumpScreen(tester, selectedIds: {'talitiainen'});

    await addRarity(tester, 'talitiainen');

    expect(formSpecies, [talitiainen]);
  });

  testWidgets('Rari with nothing selected opens the form with the rarity', (
    tester,
  ) async {
    await pumpScreen(tester, selectedIds: {});

    await addRarity(tester, 'Etelänsatakieli');

    expect(formSpecies, [Species.rare('Etelänsatakieli')]);
  });
}
