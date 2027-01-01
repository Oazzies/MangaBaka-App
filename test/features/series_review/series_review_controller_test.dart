import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/series_review/controllers/series_review_controller.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';

import '../../support/test_app.dart';
import '../transfer/support/fake_account.dart';
import '../transfer/support/fake_transfer.dart';
import 'support/fake_series_review.dart';
import 'support/review_fixtures.dart';

void main() {
  late Directory folder;
  late FakeReviewDeps deps;
  late SeriesReviewController controller;

  setUp(() async {
    await setUpEnvironment(const Environment());
    folder = await Directory.systemTemp.createTemp('mb_review');
    deps = FakeReviewDeps.sample(folder: folder);
    controller = deps.controller();
  });
  tearDown(() async {
    await tearDownEnvironment();
    await deleteFolder(folder);
  });

  List<int> ids(Iterable<ReviewItem> items) => [
    for (final i in items) i.seriesId,
  ];
  ReviewItem item(int id) =>
      controller.items.singleWhere((i) => i.seriesId == id);

  test('loads every kind, and says so when that fails', () async {
    deps.catalog.isOffline = true;
    await controller.load();
    expect(controller.errorKey, isNotNull);
    expect(controller.isLoading, isFalse);

    deps.catalog.isOffline = false;
    await controller.load();
    expect(controller.errorKey, isNull);
    expect(ids(controller.of(ReviewKind.combine)), [1]);
    expect(ids(controller.of(ReviewKind.move)), [2, 3]);
    expect(ids(controller.of(ReviewKind.removed)), [4]);
    expect(deps.account.batches, isEmpty);
  });

  test('loading again keeps what was chosen', () async {
    deps.catalog.failing.add('4');
    await controller.load();
    expect(controller.unresolved, 1);
    controller.choose(item(1), EntryField.rating, ReviewSide.old);

    deps.catalog.failing.clear();
    await controller.load();
    expect(controller.unresolved, 0);
    expect(ids(controller.items), [1, 2, 3, 4]);
    expect(item(1).values.rating, 90);
  });

  test('moves several at once and refreshes the library', () async {
    await controller.load();
    final (outcome, errorKey) = (await controller.settle(controller.movable))!;
    await pumpEventQueue();
    expect((outcome.done, outcome.failed, errorKey), (2, 0, null));
    expect(ids(controller.items), [1, 4]);
    expect(deps.account.entries.keys, unorderedEquals([1, 4, 11, 12, 13]));
    expect(deps.refreshes, 1);
  });

  test('of two merged into one series, the second is combined', () async {
    deps = FakeReviewDeps(
      folder: folder,
      gone: [
        catalogSeries(1, state: 'merged', into: 9),
        catalogSeries(2, state: 'merged', into: 9),
      ],
      others: [catalogSeries(9)],
      account: FakeAccount(
        entries: {
          1: {'progress_chapter': 5},
          2: {'progress_chapter': 8},
        },
      ),
    );
    controller = deps.controller();
    await controller.load();
    expect(ids(controller.movable), [1]);

    await controller.settle(controller.movable);
    expect(ids(controller.of(ReviewKind.combine)), [2]);
    await controller.settle([item(2)]);
    expect(controller.items, isEmpty);
    expect(deps.account.entries.keys, [9]);
    expect(deps.account.entries[9]!['progress_chapter'], 8);
  });

  test('a choice elsewhere survives settling another series', () async {
    await controller.load();
    controller.choose(item(1), EntryField.rating, ReviewSide.old);
    await controller.settle([item(4)]);
    expect(item(1).values.rating, 90);
  });

  test('takes one thing at a time', () async {
    await controller.load();
    final gate = deps.writeGate = Completer<void>();
    final moved = item(2);
    final first = controller.settle([moved]);
    expect(controller.isBusy, isTrue);
    expect(controller.isWorkingOn(moved), isTrue);
    expect(controller.isWorkingOn(item(4)), isFalse);

    expect(await controller.settle([item(4)]), isNull);
    await controller.keep(item(4));
    controller.chooseAll(item(1), ReviewSide.old);
    expect(ids(controller.items), contains(4));
    expect(item(1).isResolved, isFalse);

    gate.complete();
    expect((await first)!.$1.done, 1);
    expect(controller.isBusy, isFalse);
    expect(deps.account.entries, contains(4));
  });

  test('a failed retry loses nothing', () async {
    deps.catalog.failing.add('4');
    await controller.load();
    deps.catalog.isOffline = true;
    await controller.load();
    expect(controller.errorKey, isNotNull);
    expect(ids(controller.items), [1, 2, 3]);

    expect((await controller.settle([item(2)]))!.$1.done, 1);
    expect(ids(controller.items), [1, 3]);
    expect(controller.errorKey, isNull);
  });

  test('a lookup that fails the second time keeps what was found', () async {
    deps.catalog.failing.add('4');
    await controller.load();
    controller.choose(item(1), EntryField.rating, ReviewSide.old);
    deps.catalog.failing.addAll(['1', '2']);
    await controller.load();
    expect(ids(controller.items), [1, 2, 3]);
    expect(item(1).values.rating, 90);
    expect(controller.unresolved, 1);
  });

  test('nothing is settled while it loads again', () async {
    await controller.load();
    final moved = item(2);
    final removed = item(4);
    final loading = controller.load();
    expect(controller.isIdle, isFalse);
    expect(await controller.settle([moved]), isNull);
    await controller.keep(removed);
    await loading;
    expect(controller.isIdle, isTrue);
    expect(ids(controller.items), [1, 2, 3, 4]);
    expect(SettingsManager().keptRemovedSeries, isEmpty);
    expect(deps.account.batches, isEmpty);
  });

  test('a backup that fails writes nothing and says why', () async {
    final broken = FakeReviewDeps.sample();
    controller = broken.controller();
    await controller.load();
    final (outcome, errorKey) = (await controller.settle([item(4)]))!;
    expect(outcome.failed, 1);
    expect(errorKey, 'import_backup_failed');
    expect(ids(controller.items), [1, 2, 3, 4]);
    expect(broken.account.entries, contains(4));
    expect(broken.account.batches, isEmpty);
  });

  test('what could not be removed stays, now to be combined', () async {
    await controller.load();
    deps.deleteError = ApiException(message: 'no', statusCode: 500);
    final (outcome, errorKey) = (await controller.settle([item(2)]))!;
    expect(outcome.failed, 1);
    expect(errorKey, isNotNull);
    expect(item(2).kind, ReviewKind.combine);
    expect(item(2).differences, isEmpty);
  });

  test('keeping one changes nothing on the account', () async {
    await controller.load();
    await controller.keep(item(4));
    expect(ids(controller.items), [1, 2, 3]);
    expect(SettingsManager().keptRemovedSeries, ['4']);
    expect(deps.account.entries, contains(4));
    expect(deps.account.batches, isEmpty);

    await controller.settle([item(2)]);
    expect(ids(controller.items), [1, 3]);
  });

  test('a merged series can not be kept by mistake', () async {
    await controller.load();
    await controller.keep(item(2));
    expect(ids(controller.items), contains(2));
    expect(SettingsManager().keptRemovedSeries, isEmpty);
  });

  test('closing it while something is written is harmless', () async {
    await controller.load();
    final gate = deps.writeGate = Completer<void>();
    final settling = controller.settle([item(2)]);
    controller.dispose();
    gate.complete();
    expect((await settling)!.$1.done, 1);
  });
}
