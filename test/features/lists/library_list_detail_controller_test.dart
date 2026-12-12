import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_service.dart';
import 'package:mangabaka_app/features/lists/controllers/library_list_detail_controller.dart';
import 'package:mangabaka_app/features/lists/controllers/library_lists_controller.dart';
import 'package:mangabaka_app/features/lists/models/library_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fixtures.dart';
import '../library/library_bulk_fakes.dart';
import 'lists_fakes.dart';

void main() {
  late FakeListsService service;
  late FakeEntriesLibrary library;
  late LibraryListsController lists;
  late FakeBulkApi api;
  late LibraryListDetailController detail;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    await SettingsManager().setContentPreferences(['safe', 'suggestive']);
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    library = FakeEntriesLibrary(Fixtures.library(4));
    service = FakeListsService(
      lists: [const LibraryList(id: 1, name: 'Favourites', isPrivate: false)],
      members: {
        1: {'1000', '1001', '1002'},
      },
    );
    lists = LibraryListsController(service: service, library: library);
    api = FakeBulkApi();
    detail = LibraryListDetailController(
      lists: lists,
      listId: 1,
      bulk: LibraryBulkService(api: api, library: library),
    );
    await pumpEventQueue();
  });

  tearDown(() async {
    detail.dispose();
    lists.dispose();
    await resetServiceLocator();
  });

  test('select all and bulk changes share one selection', () async {
    var notified = 0;
    detail.addListener(() => notified++);
    detail.selectAll();
    expect(detail.selection.selected, {
      for (final e in detail.items) e.series.id,
    });
    expect(detail.selection.selected, hasLength(2));
    expect(notified, greaterThan(0));

    final result = await detail.selection.apply(
      const BulkSetVisibility(isPrivate: true),
    );
    expect(result!.allSucceeded, isTrue);
    expect(api.idCalls.single, [1000, 1001]);
    expect(detail.isSelecting, isFalse);
  });

  test('a series taken off the list leaves the selection', () async {
    detail.toggle('1000');
    detail.toggle('1001');
    await service.setMembership('1001', 1, member: false);
    await pumpEventQueue();
    expect(detail.selected, {'1000'});
  });

  test('without a bulk service only list removal works', () async {
    final plain = LibraryListDetailController(lists: lists, listId: 1);
    plain.toggle('1000');
    expect(plain.selection.canBulk, isFalse);
    expect(await plain.removeSelected(), isNull);
    expect(service.calls, contains('remove 1000 1'));
    plain.dispose();
  });
}
