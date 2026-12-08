import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_filter.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_service.dart';

import '../lists/lists_fakes.dart';
import 'library_bulk_fakes.dart';

void main() {
  late FakeBulkApi api;
  late FakeEntriesLibrary library;
  late LibraryBulkService service;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    api = FakeBulkApi();
    library = FakeEntriesLibrary(const []);
    service = LibraryBulkService(api: api, library: library);
  });

  tearDown(resetServiceLocator);

  List<String> ids(int n) => [for (var i = 1; i <= n; i++) '$i'];

  test('chunks at 100 and syncs once', () async {
    final result = await service.applyToIds(
      ids(250),
      const BulkSetState('paused'),
    );
    expect(api.idCalls.map((c) => c.length), [100, 100, 50]);
    expect(api.idCalls.expand((c) => c).toSet(), hasLength(250));
    expect(result.allSucceeded, isTrue);
    expect(result.succeeded, 250);
    await pumpEventQueue();
    expect(library.syncs, 1);
  });

  test('exactly 100 is one call', () async {
    await service.applyToIds(ids(100), const BulkDelete());
    expect(api.idCalls, hasLength(1));
  });

  test('a failed chunk is reported and keeps its ids', () async {
    api.failCall[1] = ApiException(message: 'x', statusCode: 500);
    final result = await service.applyToIds(
      ids(250),
      const BulkSetVisibility(isPrivate: true),
    );
    expect(api.idCalls, hasLength(3));
    expect(result.total, 250);
    expect(result.succeeded, 150);
    expect(result.failed, 100);
    expect(result.failedIds, {for (var i = 101; i <= 200; i++) '$i'});
    expect(result.allSucceeded, isFalse);
    await pumpEventQueue();
    expect(library.syncs, 1);
  });

  test('nothing accepted means no sync', () async {
    api.failCall[0] = ApiException(message: 'x', statusCode: 400);
    final result = await service.applyToIds(ids(3), const BulkDelete());
    expect(result.noneSucceeded, isTrue);
    expect(result.conflict, isFalse);
    await pumpEventQueue();
    expect(library.syncs, 0);
  });

  group('an outcome that is not known still syncs', () {
    for (final (name, error) in [
      ('a timeout', NetworkException(message: 't', code: 'TIMEOUT')),
      ('a network error', NetworkException(message: 'n')),
      ('a 502', ApiException(message: 'x', statusCode: 502)),
      ('an unexpected error', StateError('boom')),
    ]) {
      test('$name on ids', () async {
        api.failCall[0] = error;
        final result = await service.applyToIds(ids(3), const BulkDelete());
        expect(result.noneSucceeded, isTrue);
        await pumpEventQueue();
        expect(library.syncs, 1);
      });

      test('$name on a filter target', () async {
        api.failCall[0] = error;
        await service.applyToFilter(
          const LibraryBulkFilter(),
          10,
          const BulkSetState('dropped'),
        );
        await pumpEventQueue();
        expect(library.syncs, 1);
      });
    }
  });

  test('a refused filter target does not sync', () async {
    api.failCall[0] = ApiException(message: 'x', statusCode: 400);
    await service.applyToFilter(
      const LibraryBulkFilter(),
      10,
      const BulkSetState('dropped'),
    );
    await pumpEventQueue();
    expect(library.syncs, 0);
  });

  test('an id that is not a number is never sent', () async {
    final result = await service.applyToIds(['5', 'abc'], const BulkDelete());
    expect(api.idCalls.single, [5]);
    expect(result.failedIds, {'abc'});
    expect(result.succeeded, 1);
  });

  test('a filter target sends its expected count once', () async {
    const filter = LibraryBulkFilter(state: ['reading']);
    final result = await service.applyToFilter(
      filter,
      320,
      const BulkUpdateLists(add: [4]),
    );
    expect(api.filterCalls.single.$1, filter);
    expect(api.filterCalls.single.$2, 320);
    expect(api.idCalls, isEmpty);
    expect(result.succeeded, 320);
    await pumpEventQueue();
    expect(library.syncs, 1);
  });

  test('a 409 on a filter target is a conflict and resyncs', () async {
    api.failCall[0] = conflictError();
    final result = await service.applyToFilter(
      const LibraryBulkFilter(),
      10,
      const BulkSetState('dropped'),
    );
    expect(result.conflict, isTrue);
    expect(result.succeeded, 0);
    await pumpEventQueue();
    expect(library.syncs, 1);
  });
}
