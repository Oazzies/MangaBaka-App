import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/series_review/controllers/series_review_controller.dart';
import 'package:mangabaka_app/features/series_review/services/review_backups.dart';
import 'package:mangabaka_app/features/series_review/services/series_review_loader.dart';
import 'package:mangabaka_app/features/series_review/services/series_review_writer.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_deps.dart';

/// Puts the review together from the app's services. It shares the import's backups.
class SeriesReviewDeps {
  SeriesReviewDeps({
    required LibraryService library,
    required TransferDeps transfer,
  }) : _library = library,
       _transfer = transfer;

  factory SeriesReviewDeps.fromLocator() => SeriesReviewDeps(
    library: getIt<LibraryService>(),
    transfer: TransferDeps.fromLocator(),
  );

  final LibraryService _library;
  final TransferDeps _transfer;

  SeriesReviewController controller() => SeriesReviewController(
    loader: SeriesReviewLoader(
      readAccount: _transfer.reader.read,
      flagged: () async => SeriesReviewLoader.flaggedIn(
        await _library.watchEntriesFromDb().first,
      ),
      lookUp: _library.fetchSeriesBatch,
      saveSeries: (series) => _library.database.seriesDao.upsertSeries(series),
    ),
    writer: SeriesReviewWriter(
      readAccount: _transfer.reader.read,
      backups: ReviewBackups(_transfer.backups, _transfer.knownSeries),
      writer: _transfer.writer,
      deleteEntry: _library.deleteEntry,
    ),
    afterWrite: _library.syncLibrary,
  );

  void dispose() => _transfer.dispose();
}
