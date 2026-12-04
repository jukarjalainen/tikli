import 'package:flutter_test/flutter_test.dart';
import 'package:tikli/core/models/species.dart';
import 'package:tikli/features/species_list/bloc/species_list_bloc.dart';

import '../helpers/observation_fakes.dart';

const _homotiainen = Species(id: 'homotiainen', commonName: 'Hömötiainen');

SpeciesListState _state(Set<String> selectedIds) {
  return SpeciesListState(
    status: SpeciesListStatus.ready,
    species: const [_homotiainen, talitiainen, tikli],
    selectedSpeciesIds: selectedIds,
  );
}

void main() {
  final etelansatakieli = Species.rare('Etelänsatakieli');

  group('selectedSpecies', () {
    test('keeps the list order', () {
      expect(_state({'tikli', 'homotiainen'}).selectedSpecies, [
        _homotiainen,
        tikli,
      ]);
    });

    test('leaves out ids that are not in the list', () {
      expect(_state({'talitiainen', 'rare_x'}).selectedSpecies, [talitiainen]);
    });
  });

  group('selectedSpeciesWith', () {
    test('adds a rarity after the selected species', () {
      expect(
        _state({
          'talitiainen',
          'homotiainen',
        }).selectedSpeciesWith(etelansatakieli),
        [_homotiainen, talitiainen, etelansatakieli],
      );
    });

    test('does not add a species that is already selected', () {
      expect(
        _state({'talitiainen', 'tikli'}).selectedSpeciesWith(talitiainen),
        [talitiainen, tikli],
      );
    });

    test('adds a listed species that is not selected', () {
      expect(_state({'talitiainen'}).selectedSpeciesWith(tikli), [
        talitiainen,
        tikli,
      ]);
    });

    test('gives only the rarity when nothing is selected', () {
      expect(_state({}).selectedSpeciesWith(etelansatakieli), [
        etelansatakieli,
      ]);
    });
  });
}
