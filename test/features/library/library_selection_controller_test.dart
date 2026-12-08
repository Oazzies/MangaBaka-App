import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/controllers/library_selection_controller.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_filter.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_service.dart';

import '../lists/lists_fakes.dart';
import 'library_bulk_fakes.dart';

void main() {
  late FakeBulkApi api;
  late FakeEntriesLibrary library;
  late LibraryBulkFilter? filter;
  late List<String> visible;
  late Map<int, int>? localLists;
  late LibrarySelectionController selection;

  const reading = LibraryBulkFilter(state: ['reading']);
  List<String> ids(int n, {int from = 1}) => [
    for (var i = from; i < from + n; i++) '$i',
  ];

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    api = FakeBulkApi();
    library = FakeEntriesLibrary(const []);
    filter = reading;
    visible = ids(250);
    api.matched = 250;
    localLists = const {};
    selection = LibrarySelectionController(
      bulk: LibraryBulkService(api: api, library: library),
      scopeOf: () => (filter: filter, ids: visible),
      listCountsOf: (_) => localLists,
    );
  });

  tearDown(() async {
    selection.dispose();
    await resetServiceLocator();
  });

  Future<void> enter() async {
    selection.toggle('1');
    await pumpEventQueue();
  }

  group('select all matching offer', () {
    test('counts once on entering and offers the server count', () async {
      expect(selection.isSelecting, isFalse);
      await enter();
      expect(api.summaries, [reading]);
      expect(selection.selectAllCount, 250);
    });

    test(
      'is hidden when the server count differs from what is shown',
      () async {
        api.matched = 249;
        await enter();
        expect(selection.selectAllCount, isNull);
      },
    );

    test('is hidden when the list counts differ', () async {
      api.lists = {7: 12};
      localLists = {7: 11};
      await enter();
      expect(selection.selectAllCount, isNull);
    });

    test('is hidden until local list members are known, then judged', () async {
      api.lists = {7: 12};
      localLists = null;
      await enter();
      expect(selection.selectAllCount, isNull);
      localLists = {7: 12};
      selection.listsChanged();
      expect(selection.selectAllCount, 250);
      localLists = {7: 13};
      selection.listsChanged();
      expect(selection.selectAllCount, isNull);
    });

    test('counts only after the library caught up', () async {
      library.incomplete = true;
      await enter();
      expect(library.syncs, 1);
      expect(api.summaries, isEmpty);
      expect(selection.selectAllCount, isNull);
    });

    test('a failed catch-up sync gets no offer', () async {
      library.syncStatus.value = const LibrarySyncStatus(error: 'offline');
      await enter();
      expect(api.summaries, isEmpty);
      expect(selection.selectAllCount, isNull);
    });

    test('is not asked for when the filter does not map', () async {
      filter = null;
      await enter();
      expect(api.summaries, isEmpty);
      expect(selection.selectAllCount, isNull);
    });

    test('is not asked for above 2500', () async {
      visible = ids(2501);
      api.matched = 2501;
      await enter();
      expect(api.summaries, isEmpty);
    });

    test('a scope change recounts; an unchanged one does not', () async {
      await enter();
      selection.scopeChanged();
      await pumpEventQueue();
      expect(api.summaries, hasLength(1));
      visible = ids(10);
      filter = const LibraryBulkFilter(state: ['paused']);
      api.matched = 10;
      selection.scopeChanged();
      expect(selection.selectAllCount, isNull);
      await pumpEventQueue();
      expect(api.summaries, hasLength(2));
      expect(selection.selectAllCount, 10);
    });

    test('a stale count answering late is ignored', () async {
      final gate = Completer<void>();
      final slow = _GatedApi(gate.future)..matched = 250;
      final s = LibrarySelectionController(
        bulk: LibraryBulkService(api: slow, library: library),
        scopeOf: () => (filter: filter, ids: visible),
        listCountsOf: (_) => localLists,
      );
      s.toggle('1');
      visible = ids(5);
      filter = const LibraryBulkFilter(state: ['dropped']);
      slow.gate = null;
      slow.matched = 5;
      s.scopeChanged();
      await pumpEventQueue();
      gate.complete();
      await pumpEventQueue();
      expect(s.selectAllCount, 5);
      s.dispose();
    });

    test('no offer once everything shown is selected', () async {
      visible = ids(3);
      api.matched = 3;
      await enter();
      selection.selectAll(visible);
      expect(selection.selectAllCount, isNull);
    });
  });

  group('writes', () {
    test('all matching sends one filter call with expected_count', () async {
      await enter();
      selection.selectAllMatching();
      expect(selection.count, 250);
      expect(selection.isAllMatching, isTrue);
      final result = await selection.apply(const BulkSetState('completed'));
      expect(result!.allSucceeded, isTrue);
      expect(api.idCalls, isEmpty);
      expect(api.filterCalls.single.$1, reading);
      expect(api.filterCalls.single.$2, 250);
      expect(selection.isSelecting, isFalse);
    });

    test(
      'a scope change drops the snapshot and keeps only what is shown',
      () async {
        await enter();
        selection.selectAllMatching();
        filter = const LibraryBulkFilter(state: ['paused']);
        visible = ids(4);
        selection.scopeChanged();
        expect(selection.selected, ids(4).toSet());
        expect(selection.isAllMatching, isFalse);
        await selection.apply(const BulkSetVisibility(isPrivate: true));
        expect(api.filterCalls, isEmpty);
        expect(api.idCalls.single, [1, 2, 3, 4]);
      },
    );

    test('a scope that shows none of the selection ends it', () async {
      await enter();
      selection.selectAllMatching();
      visible = ids(5, from: 900);
      filter = const LibraryBulkFilter(state: ['dropped']);
      selection.scopeChanged();
      expect(selection.isSelecting, isFalse);
      expect(selection.selectAllCount, isNull);
    });

    test('a manual toggle after select all falls back to ids', () async {
      await enter();
      selection.selectAllMatching();
      selection.toggle('7');
      expect(selection.isAllMatching, isFalse);
      await selection.apply(const BulkSetState('paused'));
      expect(api.filterCalls, isEmpty);
      expect(api.idCalls.map((c) => c.length), [100, 100, 49]);
    });

    test(
      'select all shown takes the shown ids and writes them by id',
      () async {
        filter = null;
        visible = ids(130);
        await enter();
        selection.selectAllShown();
        expect(selection.selected, ids(130).toSet());
        expect(selection.isAllMatching, isFalse);
        await selection.apply(const BulkSetState('paused'));
        expect(api.filterCalls, isEmpty);
        expect(api.idCalls.map((c) => c.length), [100, 30]);
      },
    );

    test('removal never uses the filter target', () async {
      await enter();
      selection.selectAllMatching();
      final result = await selection.apply(const BulkDelete());
      expect(api.filterCalls, isEmpty);
      expect(api.idCalls.map((c) => c.length), [100, 100, 50]);
      expect(result!.succeeded, 250);
    });

    test(
      'a 409 keeps the selection, drops the snapshot and recounts',
      () async {
        await enter();
        selection.selectAllMatching();
        api.failCall[0] = conflictError();
        final result = await selection.apply(const BulkSetState('dropped'));
        expect(result!.conflict, isTrue);
        expect(selection.count, 250);
        expect(selection.isAllMatching, isFalse);
        await pumpEventQueue();
        expect(api.summaries, hasLength(2));
        expect(library.syncs, 3);
      },
    );

    test('partial failure keeps only the failed ids selected', () async {
      selection.selectAll(ids(150));
      api.failCall[1] = ApiException(message: 'x', statusCode: 500);
      final result = await selection.apply(const BulkSetState('paused'));
      expect(result!.succeeded, 100);
      expect(selection.selected, ids(50, from: 101).toSet());
    });

    test('close and Back wait while a change is in flight', () async {
      final gate = Completer<void>();
      final slow = _SlowWrites(gate.future);
      final s = LibrarySelectionController(
        bulk: LibraryBulkService(api: slow, library: library),
      );
      s.selectAll(ids(3));
      final pending = s.apply(const BulkSetState('paused'));
      s.clear();
      expect(s.count, 3);
      expect(s.isSelecting, isTrue);
      gate.complete();
      expect((await pending)!.allSucceeded, isTrue);
      expect(s.isSelecting, isFalse);
      s.dispose();
    });

    test('nothing selected sends nothing', () async {
      selection.begin();
      expect(await selection.apply(const BulkDelete()), isNull);
      expect(api.idCalls, isEmpty);
    });
  });

  test('begin enters an empty selection that clear leaves', () async {
    selection.begin();
    expect(selection.isSelecting, isTrue);
    expect(selection.count, 0);
    selection.clear();
    expect(selection.isSelecting, isFalse);
  });

  test('retain drops series that left the library', () {
    selection.selectAll(['1', '2', '3']);
    selection.retain({'1', '3'});
    expect(selection.selected, {'1', '3'});
  });

  test('retain that empties the selection starts the next one fresh', () async {
    await enter();
    selection.selectAllMatching();
    selection.retain({});
    expect(selection.isSelecting, isFalse);
    expect(selection.isAllMatching, isFalse);
    expect(selection.selectAllCount, isNull);
    selection.selectAll(ids(250));
    expect(selection.isAllMatching, isFalse);
    await selection.apply(const BulkSetState('paused'));
    expect(api.filterCalls, isEmpty);
  });
}

class _GatedApi extends FakeBulkApi {
  Future<void>? gate;

  _GatedApi(this.gate);

  @override
  Future<LibraryBulkSummary> summary(LibraryBulkFilter filter) async {
    final g = gate;
    final answer = matched;
    if (g != null) await g;
    summaries.add(filter);
    return LibraryBulkSummary(matched: answer, lists: const {});
  }
}

class _SlowWrites extends FakeBulkApi {
  final Future<void> gate;

  _SlowWrites(this.gate);

  @override
  Future<void> sendIds(List<int> seriesIds, LibraryBulkChange change) async {
    await gate;
    return super.sendIds(seriesIds, change);
  }
}
