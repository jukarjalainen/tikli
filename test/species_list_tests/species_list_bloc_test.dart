import 'package:flutter_test/flutter_test.dart';
import 'package:tikli/core/repositories/species_repository.dart';
import 'package:tikli/features/species_list/bloc/species_list_bloc.dart';

class _FakeSpeciesRepository extends Fake implements SpeciesRepository {}

void main() {
  late SpeciesListBloc bloc;

  /// Lets the bloc handle the events added so far.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() {
    bloc = SpeciesListBloc(speciesRepository: _FakeSpeciesRepository());
  });

  tearDown(() => bloc.close());

  group('SpeciesSelectionRemoved', () {
    test('removes a selected species', () async {
      bloc
        ..add(const SpeciesSelectionToggled('talitiainen'))
        ..add(const SpeciesSelectionToggled('tikli'))
        ..add(const SpeciesSelectionRemoved('talitiainen'));
      await settle();

      expect(bloc.state.selectedSpeciesIds, {'tikli'});
    });

    test('does not select a species that was not selected', () async {
      bloc
        ..add(const SpeciesSelectionToggled('tikli'))
        ..add(const SpeciesSelectionRemoved('rare_etelänsatakieli'));
      await settle();

      expect(bloc.state.selectedSpeciesIds, {'tikli'});
    });
  });
}
