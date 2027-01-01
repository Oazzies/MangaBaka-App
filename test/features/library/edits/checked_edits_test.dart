import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/models/waiting_edit.dart';

import 'lookup_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final h = LookupHarness();
  setUp(h.setUp);
  tearDown(h.tearDown);

  test('a raised chapter is looked up first, then sent alone', () async {
    await h.raise(12);
    expect(h.lookups, ['42']);
    expect(h.puts, [('42', '{"progress_chapter":12}')]);
    expect((await h.shown())['progress_chapter'], 12);
    expect(await h.unsent(), isEmpty);
  });

  test('so is a raised volume', () async {
    await h.run(() => h.library.raiseLibraryEntryProgress('42', volume: 3));
    expect(h.puts, [('42', '{"progress_volume":3}')]);
  });

  for (final (how, chapter) in const [('the same', 12), ('a higher', 15)]) {
    test('$how number in the account is taken and nothing sent', () async {
      final before = await h.updatedAt();
      h.server.entries[42]!['progress_chapter'] = chapter;
      await h.raise(12);
      expect(h.puts, isEmpty);
      expect((await h.shown())['progress_chapter'], chapter);
      expect(await h.unsent(), isEmpty);
      expect(await h.updatedAt(), before);
    });
  }

  test('a lower number in the account is raised', () async {
    h.server.entries[42]!['progress_chapter'] = 4;
    await h.raise(11);
    expect(h.puts, [('42', '{"progress_chapter":11}')]);
  });

  group('in the open app', () {
    late List<EditNotice> notices;
    late List<int> counts;

    setUp(() async {
      await h.library.waitingEdits.start();
      addTearDown(h.library.waitingEdits.dispose);
      await pumpEventQueue();
      notices = [];
      counts = [];
      h.library.waitingEdits.notices.listen(notices.add);
      final list = h.library.waitingEdits.list;
      list.addListener(() => counts.add(list.value.length));
    });

    test('one that is sent never shows as waiting', () async {
      h.lookup = () => null;
      await h.raise(12);
      await pumpEventQueue();
      expect(h.puts, hasLength(1));
      expect(notices, isEmpty);
      expect(counts.toSet().difference({0}), isEmpty);
    });

    test('one without a connection does', () async {
      await h.offline(
        () => h.library.raiseLibraryEntryProgress('42', chapter: 12),
      );
      await pumpEventQueue();
      expect(notices, [isA<EditSavedOnDevice>()]);
      expect(h.library.waitingEdits.list.value, hasLength(1));
    });
  });

  test('what the device already holds is not asked for again', () async {
    final before = await h.updatedAt();
    await h.raise(10);
    await h.raise(9);
    expect(h.lookups, isEmpty);
    expect(h.puts, isEmpty);
    expect(await h.updatedAt(), before);
    expect((await h.shown())['progress_chapter'], 10);
  });

  test('without a connection it waits, and the next sync compares', () async {
    await h.offline(
      () => h.library.raiseLibraryEntryProgress('42', chapter: 11),
    );
    expect((await h.shown())['progress_chapter'], 11);
    expect(await h.unsent(), ['progress_chapter']);

    h.onWebsite({'progress_chapter': 20}, later: false);
    await h.reconnect();
    expect(h.puts, isEmpty);
    expect((await h.shown())['progress_chapter'], 20);
  });

  for (final status in const [403, 500]) {
    test('it is never sent unseen when the lookup answers $status', () async {
      h.lookup = () => http.Response('', status);
      await h.raise(11);
      expect(h.puts, isEmpty);
      expect((await h.shown())['progress_chapter'], 11);
      expect(await h.unsent(), ['progress_chapter']);
    });
  }

  test('an entry that left the account is not written to', () async {
    h.server.entries.remove(42);
    await h.raise(11);
    expect(h.puts, isEmpty);

    h.server.removed.add(42);
    await h.reconnect();
    expect(h.puts, isEmpty);
    expect(await h.crud.entryFor('42'), isNull);
    expect(await h.unsent(), isEmpty);
  });

  test('a series that is not in the library is left alone', () async {
    await h.run(() => h.library.raiseLibraryEntryProgress('77', chapter: 1));
    expect(h.lookups, isEmpty);
    expect(h.puts, isEmpty);
  });

  test('other edits of the series that wait are not sent along', () async {
    await h.offline(() => h.library.updateLibraryEntryRating('42', 90));
    await h.raise(11);
    expect(h.puts, [('42', '{"progress_chapter":11}')]);
    expect(await h.unsent(), ['rating']);
    expect((await h.shown())['rating'], 90);
  });

  test('an earlier one that waits goes out with the last number', () async {
    await h.offline(
      () => h.library.raiseLibraryEntryProgress('42', chapter: 11),
    );
    await h.raise(12);
    expect(h.puts, [('42', '{"progress_chapter":12}')]);
    expect(await h.unsent(), isEmpty);
  });

  test('a refused one is taken back and told', () async {
    final refused = <String>[];
    h.library.editSender.onRefused = refused.addAll;
    final before = await h.updatedAt();
    h.answers = (_) => http.Response('', 422);
    await h.raise(11);
    expect((await h.shown())['progress_chapter'], 10);
    expect(await h.unsent(), isEmpty);
    expect(refused, ['42']);
    expect(await h.updatedAt(), before);
  });

  test('one that has to wait is told to what sends it later', () async {
    final tried = <bool>[];
    h.library.editSender.onWaits = ({required wasTried}) => tried.add(wasTried);
    await h.offline(
      () => h.library.raiseLibraryEntryProgress('42', chapter: 11),
    );
    expect(tried, [true]);
  });

  test('the last chapter completes the series when the setting says '
      'always', () async {
    await SettingsManager().setAutoCompleteSeriesStatus(
      AutoCompleteProgressMode.always,
    );
    await h.raise(99);
    expect(h.puts.map((p) => jsonDecode(p.$2)), [
      {'state': 'completed', 'progress_chapter': 99, 'progress_volume': 9},
    ]);
  });

  test('an edit of another account under the same series stays '
      'put', () async {
    await h.db.unsentEditsDao.save(
      UnsentEditsTableCompanion.insert(
        seriesId: '42',
        field: 'rating',
        value: '70',
        base: '50',
        editedAtMs: 1,
        isWaiting: const Value(true),
        account: const Value('somebody else'),
      ),
    );
    await h.raise(11);
    expect(h.puts, [('42', '{"progress_chapter":11}')]);
  });
}
