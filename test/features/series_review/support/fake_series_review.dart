import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series_review/controllers/series_review_controller.dart';
import 'package:mangabaka_app/features/series_review/screens/series_review_deps.dart';
import 'package:mangabaka_app/features/series_review/screens/series_review_screen.dart';
import 'package:mangabaka_app/features/series_review/services/review_backups.dart';
import 'package:mangabaka_app/features/series_review/services/series_review_loader.dart';
import 'package:mangabaka_app/features/series_review/services/series_review_writer.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';

import '../../transfer/support/fake_account.dart';
import 'review_fixtures.dart';

/// The screen with one series of each kind.
Widget sampleSeriesReview() =>
    const SeriesReviewScreen(deps: FakeReviewDeps.sample);

/// The whole review against an account in memory; backups go to [folder], or nowhere without one.
class FakeReviewDeps extends Fake implements SeriesReviewDeps {
  FakeReviewDeps({
    required this.account,
    required this.gone,
    Iterable<Series> others = const [],
    this.folder,
  }) : catalog = FakeCatalog([...gone, ...others]);

  /// One of each kind: 1 became 11, which is in the library too, 2 and 3 became 12 and 13, and 4 is
  /// removed.
  factory FakeReviewDeps.sample({Directory? folder}) => FakeReviewDeps(
    folder: folder,
    gone: [
      catalogSeries(1, state: 'merged', into: 11),
      catalogSeries(2, state: 'merged', into: 12),
      catalogSeries(3, state: 'merged', into: 13),
      catalogSeries(4, state: 'deleted'),
    ],
    others: [
      for (final id in const [11, 12, 13]) catalogSeries(id),
    ],
    account: FakeAccount(
      entries: {
        1: {
          'progress_chapter': 40,
          'progress_volume': 4,
          'rating': 90,
          'note': 'old note',
        },
        2: {'state': 'completed', 'progress_chapter': 120, 'rating': 80},
        3: {'state': 'plan_to_read'},
        4: {'state': 'dropped', 'progress_chapter': 3},
        11: {'progress_chapter': 12, 'rating': 70, 'note': 'new note'},
      },
    ),
  );

  final FakeAccount account;
  final List<Series> gone;
  final FakeCatalog catalog;
  final Directory? folder;

  /// Holds back every batch that is written while it is set.
  Completer<void>? writeGate;
  Object? deleteError;
  int refreshes = 0;

  late final BackupStore backups = BackupStore(
    root: () async =>
        folder ?? (throw const FileSystemException('the disk is full')),
    owner: () async => 'me',
  );

  @override
  SeriesReviewController controller() => SeriesReviewController(
    loader: SeriesReviewLoader(
      readAccount: () => account.reader.read(),
      flagged: () async => [
        for (final series in gone)
          if (account.entries.containsKey(int.parse(series.id))) series,
      ],
      lookUp: catalog.lookUp,
      saveSeries: (_) async {},
    ),
    writer: SeriesReviewWriter(
      readAccount: () => account.reader.read(),
      backups: ReviewBackups(backups, () async => const {}),
      writer: AccountWriter((sent, {required insertOnly}) async {
        await writeGate?.future;
        await account.batch(sent, insertOnly: insertOnly);
      }, pause: (_) async {}),
      deleteEntry: (id) async {
        if (deleteError case final error?) throw error;
        account.entries.remove(int.parse(id));
      },
    ),
    afterWrite: () async => refreshes++,
  );

  @override
  void dispose() {}
}
