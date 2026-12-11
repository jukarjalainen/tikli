import 'package:flutter_test/flutter_test.dart';
import 'package:tikli/core/models/custom_list.dart';
import 'package:tikli/core/repositories/custom_list_repository.dart';
import 'package:tikli/core/services/database_service.dart';

import '../helpers/observation_fakes.dart';

void main() {
  late FakeDatabaseService database;
  late CustomListRepository repository;

  /// Lets the repository finish loading.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  Future<void> start({String? activeCustomListId}) async {
    database = FakeDatabaseService(
      customLists: [pihapinna, mokki],
      activeCustomListId: activeCustomListId,
    );
    repository = fakeCustomListRepository(databaseService: database);
    addTearDown(repository.dispose);
    await settle();
  }

  group('CustomListRepository.delete', () {
    test('removes the list and tells listeners', () async {
      await start(activeCustomListId: pihapinna.id);
      final snapshots = <CustomListsSnapshot>[];
      final subscription = repository.watch().listen(snapshots.add);
      addTearDown(subscription.cancel);
      await settle();

      await repository.delete(mokki.id);
      await settle();

      expect(database.customListIds, [pihapinna.id]);
      expect(snapshots.last.lists.map((CustomList list) => list.id), [
        pihapinna.id,
      ]);
      expect(snapshots.last.activeId, pihapinna.id);
      expect(
        await database.getSetting(DatabaseService.activeCustomListIdKey),
        pihapinna.id,
      );
    });

    test('leaves no list active when the active one is deleted', () async {
      await start(activeCustomListId: pihapinna.id);

      await repository.delete(pihapinna.id);

      expect(repository.current!.activeId, isNull);
      expect(repository.current!.lists.map((list) => list.id), [mokki.id]);
      expect(
        await database.getSetting(DatabaseService.activeCustomListIdKey),
        isNull,
      );
    });

    test('rejects an unknown list', () async {
      await start();

      expect(() => repository.delete('missing'), throwsArgumentError);
    });
  });
}
