import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/series_review/controllers/series_review_controller.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/series_review/screens/series_review_deps.dart';
import 'package:mangabaka_app/features/series_review/services/series_review_loader.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_deps.dart';

import '../../support/test_app.dart';
import '../transfer/support/fake_transfer.dart';
import 'support/simulated_server.dart';

/// The review on the app's own services, against a server that answers over HTTP.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  late Directory folder;
  late SimulatedServer server;
  late LibraryService library;
  late SeriesReviewDeps deps;
  late SeriesReviewController controller;

  setUp(() async {
    await setUpEnvironment(const Environment());
    folder = await Directory.systemTemp.createTemp('mb_review');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(paths, (_) async => folder.path);

    Map<String, Object?> series(int id, {String state = 'active', int? into}) =>
        {'id': id, 'title': 'S$id', 'state': state, 'merged_with': into};
    server =
        SimulatedServer([
            series(1, state: 'merged', into: 11),
            series(2, state: 'merged', into: 12),
            series(3, state: 'merged', into: 11),
            series(4, state: 'deleted'),
            series(5),
            series(11),
            series(12),
          ])
          ..add(1, {'progress_chapter': 40, 'rating': 90})
          ..add(2, {
            'state': 'completed',
            'progress_chapter': 120,
            'is_private': true,
            'note': 'mine',
          })
          ..add(4, {'state': 'dropped'})
          ..add(5, {})
          ..add(11, {'progress_chapter': 12, 'rating': 70});
    HttpOverrides.global = server;

    await getIt.unregister<LibraryService>();
    library = LibraryService(auth: SyncingAuth());
    getIt.registerSingleton<LibraryService>(library);
    await library.syncLibrary();
    deps = SeriesReviewDeps.fromLocator();
    controller = deps.controller();
  });
  tearDown(() async {
    controller.dispose();
    deps.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(paths, null);
    await tearDownEnvironment();
    await deleteFolder(folder);
  });

  Future<Map<String, int?>> onDevice() async => {
    for (final entry in await library.watchEntriesFromDb().first)
      entry.series.id: entry.progressChapter?.toInt(),
  };

  ReviewItem item(int id) =>
      controller.items.singleWhere((i) => i.seriesId == id);

  test('settles all three kinds and leaves the device up to date', () async {
    final flagged = SeriesReviewLoader.flaggedIn(
      await library.watchEntriesFromDb().first,
    );
    expect([for (final s in flagged) s.id], unorderedEquals(['1', '2', '4']));

    await controller.load();
    expect(controller.errorKey, isNull);
    expect(
      [for (final i in controller.items) (i.seriesId, i.kind)],
      [(1, ReviewKind.combine), (2, ReviewKind.move), (4, ReviewKind.removed)],
    );

    final moved = (await controller.settle([item(2)]))!.$1;
    expect((moved.done, moved.failed), (1, 0));
    expect(server.entries[12], containsPair('progress_chapter', 120));
    expect(server.entries[12], containsPair('is_private', true));
    expect(server.entries[12], containsPair('note', 'mine'));
    expect(server.entries[12]!['finish_date'], isNull);

    controller.choose(item(1), EntryField.rating, ReviewSide.current);
    expect((await controller.settle([item(1)]))!.$1.done, 1);
    expect(server.entries[11], containsPair('progress_chapter', 40));
    expect(server.entries[11], containsPair('rating', 70));

    expect((await controller.settle([item(4)]))!.$1.done, 1);
    expect(controller.items, isEmpty);
    expect(server.writes, [
      'batch 12',
      'batch 12',
      'delete 2',
      'batch 11',
      'delete 1',
      'delete 4',
    ]);

    await library.syncLibrary();
    expect(await onDevice(), {'5': null, '11': 40, '12': 120});
  });

  group('what a first try left behind', () {
    Future<(int done, int failed)> settle(int id) async {
      final (outcome, _) = (await controller.settle([item(id)]))!;
      return (outcome.done, outcome.failed);
    }

    setUp(() => controller.load());

    test('a refused delete only has to be done again', () async {
      server
        ..add(1, {...server.entries[1]!, 'note': 'old'})
        ..add(11, {...server.entries[11]!, 'note': 'new'});
      await library.syncLibrary();
      await controller.load();
      controller
        ..choose(item(1), EntryField.note, ReviewSide.both)
        ..choose(item(1), EntryField.chapter, ReviewSide.current)
        ..choose(item(1), EntryField.rating, ReviewSide.current);

      server.refuse = (request) => request.startsWith('DELETE') ? 403 : null;
      expect(await settle(1), (0, 1));
      expect(server.entries.keys, containsAll([1, 11]));
      expect(item(1).isResolved, isTrue);

      server
        ..refuse = null
        ..writes.clear();
      expect(await settle(1), (1, 0));
      expect(server.writes, ['delete 1']);
      expect(server.entries[11], containsPair('note', 'new\n\nold'));
      expect(server.entries[11], containsPair('progress_chapter', 12));
    });

    test('a date the server filled in holds the old entry back', () async {
      var batches = 0;
      server.refuse = (request) =>
          request.endsWith('/batch') && request.startsWith('POST')
          ? (++batches == 2 ? 403 : null)
          : null;
      expect(await settle(2), (0, 1));
      expect(server.entries[12]!['finish_date'], SimulatedServer.today);
      expect(server.entries, contains(2));

      server.refuse = null;
      expect(await settle(2), (1, 0));
      expect(server.entries[12]!['finish_date'], isNull);
      expect(server.entries, isNot(contains(2)));
    });

    test('a result that could not be read is looked up again', () async {
      var reads = 0;
      server.refuse = (request) =>
          request.endsWith('/changes') && ++reads > 1 ? 403 : null;
      expect(await settle(2), (0, 1));
      expect(server.entries.keys, containsAll([2, 12]));

      server.refuse = null;
      expect(await settle(2), (0, 0), reason: 'it finds the new entry first');
      expect(await settle(2), (1, 0));
      expect(server.entries[12]!['finish_date'], isNull);
      expect(server.entries, isNot(contains(2)));
    });

    test('what the user set in the meantime stays', () async {
      server.refuse = (request) => request.startsWith('POST') ? 400 : null;
      expect(await settle(2), (0, 1));
      server
        ..refuse = null
        ..add(12, {'progress_chapter': 150, 'start_date': '2026-12-30'});
      expect(await settle(2), (0, 0));
      expect(await settle(2), (1, 0));
      expect(server.entries[12], containsPair('start_date', '2026-12-30'));
      expect(server.entries[12], containsPair('progress_chapter', 150));
    });

    test('a date of today that the user set in the meantime stays', () async {
      server.refuse = (request) => request.startsWith('POST') ? 400 : null;
      expect(await settle(2), (0, 1));
      server
        ..refuse = null
        ..add(12, {
          ...server.entries[2]!,
          'series_id': 12,
          'start_date': SimulatedServer.today,
        });
      expect(await settle(2), (0, 0));
      expect(await settle(2), (1, 0));
      expect(server.entries[12]!['start_date'], SimulatedServer.today);
    });

    test('a date that another old entry brought since stays', () async {
      server
        ..add(1, {'progress_chapter': 10, 'start_date': SimulatedServer.today})
        ..add(3, {'progress_chapter': 15});
      await library.syncLibrary();
      await controller.load();
      server.refuse = (request) => request.startsWith('DELETE') ? 403 : null;
      expect(await settle(3), (0, 1));
      server.refuse = null;
      expect(await settle(1), (1, 0));
      expect(await settle(3), (1, 0));
      expect(server.entries[11]!['start_date'], SimulatedServer.today);
      expect(server.entries[11], containsPair('progress_chapter', 15));
    });
  });

  test('a date that came with another old entry stays', () async {
    server
      ..add(1, {'progress_chapter': 10, 'start_date': '2024-01-01'})
      ..add(3, {'progress_chapter': 5});
    await library.syncLibrary();
    await controller.load();
    expect((await controller.settle([item(1)]))!.$1.done, 1);
    expect((await controller.settle([item(3)]))!.$1.done, 1);
    expect(server.entries[11], containsPair('start_date', '2024-01-01'));
    expect(server.entries[11], containsPair('progress_chapter', 12));
  });

  test('a date set elsewhere stays when the new entry needs nothing', () async {
    server.add(1, {'progress_chapter': 5});
    await library.syncLibrary();
    await controller.load();
    server.add(11, {
      ...server.entries[11]!,
      'start_date': SimulatedServer.today,
    });
    expect((await controller.settle([item(1)]))!.$1.movedOn, 1);
    expect((await controller.settle([item(1)]))!.$1.done, 1);
    expect(server.entries[11]!['start_date'], SimulatedServer.today);
  });

  test('undoing takes back the dates the server fills in as well', () async {
    server.add(1, {'state': 'completed', 'progress_chapter': 40});
    await library.syncLibrary();
    await controller.load();
    final before = {...server.entries[11]!};
    var batches = 0;
    server.refuse = (request) =>
        request.startsWith('POST') && ++batches == 2 ? 403 : null;
    expect((await controller.settle([item(1)]))!.$1.failed, 1);
    expect(server.entries[11]!['finish_date'], SimulatedServer.today);
    expect((await controller.settle([item(1)]))!.$1.done, 1);
    expect(server.entries[11], containsPair('state', 'completed'));
    expect(server.entries[11]!['finish_date'], isNull);

    final transfer = TransferDeps.fromLocator();
    final backups = transfer.backupsController();
    addTearDown(() {
      backups.dispose();
      transfer.dispose();
    });
    await backups.load();
    final undone = await backups.undo(
      backups.items.singleWhere((b) => b.canUndo).id,
    );
    expect((undone!.restored, undone.failed), (1, 0));
    final after = server.entries[11]!;
    for (final field in ['state', 'progress_chapter', 'rating']) {
      expect(after[field], before[field], reason: field);
    }
    expect((after['start_date'], after['finish_date']), (null, null));
  });
}
