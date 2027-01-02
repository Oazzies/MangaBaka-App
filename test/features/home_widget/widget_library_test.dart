import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/home_widget/services/widget_library.dart';

import '../library/library_crud_test_harness.dart';

void main() {
  final h = LibraryCrudTestHarness();
  setUp(h.setUp);
  tearDown(h.tearDown);

  test('reads the series being read, now or again', () async {
    for (final (id, state) in const [
      ('1', 'reading'),
      ('2', 'rereading'),
      ('3', 'completed'),
      ('4', 'paused'),
      ('5', 'plan_to_read'),
    ]) {
      await h.seedEntry(id, state: state, chapter: int.parse(id));
    }
    final entries = await WidgetLibrary(h.db).load();
    expect(
      {for (final e in entries) e.series.id: e.progressChapter},
      {'1': 1, '2': 2},
    );
    expect(entries.first.series.displayTitle, 'Series 1');
  });

  test('tells when the library changes', () async {
    final changed = expectLater(WidgetLibrary(h.db).changes, emits(anything));
    await h.seedEntry('1');
    await changed;
  });
}
