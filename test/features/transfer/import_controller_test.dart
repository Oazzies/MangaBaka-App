import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_controller.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/models/import_table.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';
import 'package:mangabaka_app/features/transfer/services/library_importer.dart';
import 'package:mangabaka_app/features/transfer/services/readers/mihon_backup.dart';
import 'package:mangabaka_app/features/transfer/services/readers/proto_fields.dart';
import 'package:mangabaka_app/features/transfer/services/series_matcher.dart';
import 'package:mangabaka_app/features/transfer/services/tracker_profiles.dart';

import 'support/fake_account.dart';

Series series(int id, String title) =>
    Series.fromJson({'id': id, 'title': title, 'state': 'active'});

void main() {
  late Directory root;
  late FakeAccount account;
  late Map<String, List<Series>> titles;
  Object? matchError;
  Completer<void>? gate;
  late int refreshed;
  late DateTime clock;
  Future<Directory> Function()? folder;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('mb_flow');
    account = FakeAccount(
      entries: {
        1: {'progress_chapter': 40},
      },
    );
    titles = {
      'Berserk': [series(1, 'Berserk')],
      'Monster': [series(2, 'Monster')],
      'Akira': [series(3, 'Akira')],
    };
    matchError = null;
    gate = null;
    refreshed = 0;
    clock = DateTime.utc(2026, 12, 26);
    folder = null;
  });
  tearDown(() => root.delete(recursive: true));

  ImportController build({http.Client? client}) {
    final controller = ImportController(
      readAccount: account.reader.read,
      knownSeries: () async => {1: series(1, 'Berserk')},
      matcher: (known) => SeriesMatcher(
        known: known,
        byId: (_) async => const SeriesLookup([]),
        bySource: (_, _) async => const [],
        byTitle: (title) async {
          await gate?.future;
          if (matchError case final error?) throw error;
          return titles[title] ?? const [];
        },
      ),
      importer: LibraryImporter(
        reader: account.reader,
        backups: BackupStore(
          root: folder ?? () async => root,
          owner: () async => 'me',
        ),
        writer: AccountWriter(account.batch, pause: (_) async {}),
        actions: account.actions,
      ),
      profiles: TrackerProfiles(
        client: client ?? MockClient((_) async => http.Response('', 404)),
      ),
      afterWrite: () async => refreshed++,
      now: () => clock,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  test('goes from pasted text to a finished import', () async {
    final c = build();
    final phases = <ImportPhase>[];
    c.addListener(() {
      if (phases.isEmpty || phases.last != c.phase) phases.add(c.phase);
    });

    await c.openText('Monster\nNobody knows this\nAkira');
    expect(c.phase, ImportPhase.review);
    expect(c.review!.count(RowKind.added), 2);
    expect(c.review!.count(RowKind.notFound), 1);
    expect(account.writes, 0, reason: 'nothing is written before a yes');

    await c.import();
    expect(phases, [
      ImportPhase.source,
      ImportPhase.matching,
      ImportPhase.review,
      ImportPhase.importing,
      ImportPhase.done,
    ]);
    expect(c.outcome!.added.length, 2);
    expect(account.entries[2]!['state'], 'plan_to_read');
    expect(refreshed, 1);
  });

  test('without a backup nothing is imported', () async {
    folder = () async => throw const FileSystemException('disk full');
    final c = build();
    await c.openText('Monster');
    await c.import();
    expect(c.phase, ImportPhase.review);
    expect(c.errorKey, isNotNull);
    expect(account.writes, 0);
    expect(refreshed, 0);
  });

  test('says when there is nothing to import', () async {
    final c = build();
    await c.openText('  \n ');
    expect(c.phase, ImportPhase.source);
    expect(c.errorKey, 'import_no_titles');
    expect(c.isReading, isFalse);
  });

  test('an unreadable account stops the import before matching', () async {
    account.readError = NetworkException(message: 'offline');
    final c = build();
    await c.openText('Monster');
    expect(c.phase, ImportPhase.source);
    expect(c.errorKey, 'error_network');
    expect(c.review, isNull);
  });

  test('a table waits for its columns and comes back to them', () async {
    final c = build();
    await c.openFiles([
      ('mine.csv', utf8.encode('title,score\nMonster,8\nAkira,6')),
    ]);
    expect(c.phase, ImportPhase.columns);

    final scoreColumn = c.table!.columns.indexWhere((x) => x.header == 'score');
    c.setTable(
      c.table!.assign(scoreColumn, TableField.rating).withRatingScale(10),
    );
    await c.match();
    expect(c.phase, ImportPhase.review);
    expect(c.review!.plan.changes.first.values.rating, 80);

    c.back();
    expect(c.phase, ImportPhase.columns);
    expect(c.table!.ratingScale, 10);
    c.back();
    expect(c.phase, ImportPhase.source);
    expect(c.file, isNull);
  });

  test('leaving while matching drops the late answers', () async {
    gate = Completer();
    final c = build();
    final opening = c.openText('Monster\nBerserk');
    await pumpEventQueue();
    expect(c.phase, ImportPhase.matching);
    c.back();
    gate!.complete();
    await opening;
    expect(c.phase, ImportPhase.source);
    expect(c.review, isNull);
  });

  test('tries the failed ones again and keeps the rest', () async {
    matchError = NetworkException(message: 'offline');
    final c = build();
    await c.openText('Monster\nAkira');
    expect(c.review!.count(RowKind.failed), 2);
    matchError = null;
    await c.retryFailed();
    expect(c.phase, ImportPhase.review);
    expect(c.review!.count(RowKind.added), 2);
  });

  test('estimates the time left from the ones that took a request', () async {
    final names = [for (var i = 0; i < 40; i++) 'Title $i'];
    var answered = 0;
    final waits = <Completer<List<Series>>>[];
    final c = ImportController(
      readAccount: account.reader.read,
      knownSeries: () async => const {},
      matcher: (known) => SeriesMatcher(
        byId: (_) async => const SeriesLookup([]),
        bySource: (_, _) async => const [],
        byTitle: (_) {
          final wait = Completer<List<Series>>();
          waits.add(wait);
          return wait.future;
        },
      ),
      importer: LibraryImporter(
        reader: account.reader,
        backups: BackupStore(root: () async => root, owner: () async => 'me'),
        writer: AccountWriter(account.batch),
        actions: account.actions,
      ),
      profiles: TrackerProfiles(),
      now: () => clock,
    );
    addTearDown(c.dispose);
    unawaited(c.openText(names.join('\n')));
    await pumpEventQueue();
    expect(c.timeLeft, isNull);

    while (answered < 10) {
      waits[answered++].complete(const []);
      await pumpEventQueue();
    }
    clock = clock.add(const Duration(seconds: 10));
    expect(c.timeLeft, const Duration(seconds: 30));
  });

  test('hands a Mihon backup back with tracking', () async {
    final manga = ProtoWriter()
      ..varint(1, 1)
      ..string(2, '/m')
      ..string(3, 'Monster');
    final backup = ProtoWriter()..bytes(1, manga.take());
    final c = build();
    await c.openFiles([('b.tachibk', backup.take())]);
    expect(c.file!.format, ImportFormat.mihon);

    final Uint8List out = c.review!.track(c.file!.mihon!);
    final again = MihonBackup.tryParse(out)!;
    expect(again.linkedCount, 1);
    expect(again.entries.single.seriesId, 2);
  });

  test('passes the steps on while it writes', () async {
    final c = build();
    await c.openText('Monster');
    final steps = <ImportStep>{};
    c.addListener(() {
      if (c.phase == ImportPhase.importing) steps.add(c.step);
    });
    await c.import();
    expect(steps, ImportStep.values.toSet());
  });
}
