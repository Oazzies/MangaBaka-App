import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'library_crud_test_harness.dart';

void main() {
  final h = LibraryCrudTestHarness();

  setUp(h.setUp);
  tearDown(h.tearDown);

  test('a failing database watch reaches the readers as an error', () async {
    await h.db.customStatement(
      'DROP TABLE ${h.db.libraryEntriesTable.actualTableName}',
    );
    final error = Completer<Object>();

    final sub = h.service.watchEntriesFromDb().listen(
      (_) {},
      onError: (Object e) => error.complete(e),
    );
    addTearDown(sub.cancel);

    expect(await error.future.timeout(const Duration(seconds: 5)), isNotNull);
  });
}
