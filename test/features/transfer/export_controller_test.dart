import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/controllers/export_controller.dart';
import 'package:mangabaka_app/features/transfer/models/library_export.dart';

import 'support/fake_account.dart';

Series series(int id) => Series.fromJson({
  'id': id,
  'title': 'Series $id',
  'state': 'active',
  if (id == 1)
    'source': {
      'my_anime_list': {'id': 101},
    },
});

void main() {
  late FakeAccount account;
  late List<List<String>> asked;
  Set<String> failing = const {};

  setUp(() {
    asked = [];
    failing = const {};
    account = FakeAccount(
      entries: {
        1: {'state': 'reading'},
        2: {'state': 'completed'},
        3: {'state': 'completed'},
      },
    );
  });

  ExportController build() {
    final c = ExportController(
      readAccount: account.reader.read,
      knownSeries: () async => {1: series(1)},
      fetchSeries: (ids) async {
        asked.add(ids);
        return SeriesLookup([
          for (final id in ids)
            if (!failing.contains(id)) series(int.parse(id)),
        ], failed: failing);
      },
      now: () => DateTime.utc(2026, 12, 26),
    );
    addTearDown(c.dispose);
    return c;
  }

  test('counts by status and fetches only the titles it lacks', () async {
    final c = build();
    expect(c.result, isNull);
    await c.load();
    expect(asked, [
      ['2', '3'],
    ]);
    expect(
      (c.count('reading'), c.count('completed'), c.count('paused')),
      (1, 2, 0),
    );
    expect(c.result!.count, 3);
    expect(c.fileName, 'mangabaka-library-2026-12-26.json');
  });

  test('follows the chosen statuses and format', () async {
    final c = build();
    await c.load();
    c
      ..format = ExportFormat.plain
      ..toggle('completed');
    expect(c.includes('completed'), isFalse);
    expect(c.result!.text, 'Series 1');
    c.toggle('completed');
    expect(c.result!.count, 3);
  });

  test('names what MyAnimeList has no page for', () async {
    final c = build();
    await c.load();
    c.format = ExportFormat.myAnimeList;
    expect(c.result!.count, 1);
    expect(c.result!.leftOut, ['Series 2', 'Series 3']);
  });

  test('a title that could not be fetched fails the load', () async {
    failing = {'3'};
    final c = build();
    await c.load();
    expect(c.isLoaded, isFalse);
    expect(c.errorKey, 'error_generic');

    failing = const {};
    await c.load();
    expect(c.errorKey, isNull);
    expect(c.result!.count, 3);
  });

  test('says why the library could not be read', () async {
    account.readError = NetworkException(message: 'offline');
    final c = build();
    await c.load();
    expect(c.errorKey, 'error_network');
    expect(c.isLoading, isFalse);
  });
}
