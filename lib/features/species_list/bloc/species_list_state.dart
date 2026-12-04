part of 'species_list_bloc.dart';

enum SpeciesListStatus { initial, loading, ready, failure }

class SpeciesListState extends Equatable {
  const SpeciesListState({
    this.status = SpeciesListStatus.initial,
    this.species = const [],
    this.selectedSpeciesIds = const <String>{},
    this.errorMessage,
  });

  final SpeciesListStatus status;
  final List<Species> species;
  final Set<String> selectedSpeciesIds;
  final String? errorMessage;

  SpeciesListState copyWith({
    SpeciesListStatus? status,
    List<Species>? species,
    Set<String>? selectedSpeciesIds,
    String? errorMessage,
  }) {
    return SpeciesListState(
      status: status ?? this.status,
      species: species ?? this.species,
      selectedSpeciesIds: selectedSpeciesIds ?? this.selectedSpeciesIds,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    species,
    selectedSpeciesIds,
    errorMessage,
  ];

  bool get hasSelection => selectedSpeciesIds.isNotEmpty;

  /// The selected species, in list order.
  List<Species> get selectedSpecies =>
      species
          .where((species) => selectedSpeciesIds.contains(species.id))
          .toList();

  /// The selected species with [extra] added last, unless it is already
  /// selected. Used to take a species from the "Rari" dialog along with the
  /// species picked from the list.
  List<Species> selectedSpeciesWith(Species extra) {
    final selected = selectedSpecies;
    if (selected.any((species) => species.id == extra.id)) {
      return selected;
    }
    return [...selected, extra];
  }
}
