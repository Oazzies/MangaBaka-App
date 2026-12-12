import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/controllers/library_selection_controller.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_filter.dart';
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

    test(
      'select all shown takes the counted path when it is on offer',
      () async {
        await enter();
        expect(selection.selectAllCount, 250);
        selection.selectAllShown();
        expect(selection.isAllMatching, isTrue);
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
