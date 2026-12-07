import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/library/controllers/library_order_freeze.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

import '../../support/fixtures.dart';

void main() {
  final series = {
    for (final i in [1, 2, 3, 4]) i: Series.fromJson(Fixtures.seriesJson(i)),
  };
  LibraryEntry entry(int i) =>
      LibraryEntry(id: 'e$i', state: 'reading', series: series[i]!);
  List<String> ids(List<LibraryEntry> order) => [
    for (final e in order) e.series.id,
  ];
  List<String> idsOf(List<int> order) => [for (final i in order) series[i]!.id];
  List<LibraryEntry> sorted(List<int> order) => [
    for (final i in order) entry(i),
  ];

  test('keeps the order it first showed when the sort moves a row', () {
    final freeze = LibraryOrderFreeze();
    expect(ids(freeze.apply(sorted([1, 2, 3]), 'ctx')), idsOf([1, 2, 3]));

    expect(ids(freeze.apply(sorted([3, 1, 2]), 'ctx')), idsOf([1, 2, 3]));
  });

  test('places a new entry before the one it precedes in the sort', () {
    final freeze = LibraryOrderFreeze()..apply(sorted([1, 2, 3]), 'ctx');

    expect(ids(freeze.apply(sorted([3, 4, 1, 2]), 'ctx')), idsOf([4, 1, 2, 3]));
    expect(ids(freeze.apply(sorted([2, 1]), 'ctx')), idsOf([1, 2]));
  });

  test('a new sort context sorts afresh', () {
    final freeze = LibraryOrderFreeze()..apply(sorted([1, 2, 3]), 'ctx');

    expect(ids(freeze.apply(sorted([3, 1, 2]), 'other')), idsOf([3, 1, 2]));
  });

  test('thaw sorts afresh and tells listeners', () {
    final freeze = LibraryOrderFreeze()..apply(sorted([1, 2, 3]), 'ctx');
    var notified = 0;
    freeze.addListener(() => notified++);

    freeze.thaw();

    expect(notified, 1);
    expect(ids(freeze.apply(sorted([3, 1, 2]), 'ctx')), idsOf([3, 1, 2]));
  });

  test('a finished sync thaws, a starting one does not', () {
    final sync = ValueNotifier(LibrarySyncStatus());
    final freeze = LibraryOrderFreeze(sync: sync)
      ..apply(sorted([1, 2, 3]), 'ctx');
    addTearDown(freeze.dispose);

    sync.value = LibrarySyncStatus(isSyncing: true);
    expect(ids(freeze.apply(sorted([3, 1, 2]), 'ctx')), idsOf([1, 2, 3]));

    sync.value = LibrarySyncStatus();
    expect(ids(freeze.apply(sorted([3, 1, 2]), 'ctx')), idsOf([3, 1, 2]));
  });
}
