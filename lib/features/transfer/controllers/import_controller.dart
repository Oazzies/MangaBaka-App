import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_file.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/models/import_table.dart';
import 'package:mangabaka_app/features/transfer/services/library_importer.dart';
import 'package:mangabaka_app/features/transfer/services/readers/import_reader.dart';
import 'package:mangabaka_app/features/transfer/services/series_matcher.dart';
import 'package:mangabaka_app/features/transfer/services/tracker_profiles.dart';

enum ImportPhase { source, columns, matching, review, importing, done }

/// Walks one import from its source to its result. Leaving a phase drops whatever it had running.
class ImportController extends ChangeNotifier {
  ImportController({
    required Future<AccountSnapshot> Function() readAccount,
    required Future<Map<int, Series>> Function() knownSeries,
    required SeriesMatcher Function(Map<int, Series> known) matcher,
    required LibraryImporter importer,
    required TrackerProfiles profiles,
    Future<void> Function()? afterWrite,
    this.addAs = 'plan_to_read',
    DateTime Function()? now,
  }) : _readAccount = readAccount,
       _knownSeries = knownSeries,
       _newMatcher = matcher,
       _importer = importer,
       _profiles = profiles,
       _afterWrite = afterWrite,
       _now = now ?? DateTime.now;

  static final _logger = LoggingService.logger;

  final Future<AccountSnapshot> Function() _readAccount;
  final Future<Map<int, Series>> Function() _knownSeries;
  final SeriesMatcher Function(Map<int, Series> known) _newMatcher;
  final LibraryImporter _importer;
  final TrackerProfiles _profiles;
  final Future<void> Function()? _afterWrite;
  final DateTime Function() _now;
  final String addAs;

  ImportPhase _phase = ImportPhase.source;
  bool _isReading = false;
  String? _errorKey;
  ImportFile? _file;
  ImportReview? _review;
  SeriesMatcher? _matcher;
  ImportStep _step = ImportStep.backingUp;
  int _written = 0;
  ImportOutcome? _outcome;
  DateTime? _searchingSince;
  int _foundAtOnce = 0;
  int _run = 0;
  bool _disposed = false;

  ImportPhase get phase => _phase;

  /// A file or a profile is being read.
  bool get isReading => _isReading;
  String? get errorKey => _errorKey;
  ImportFile? get file => _file;
  ImportTable? get table => _file?.table;
  ImportReview? get review => _review;
  ImportStep get step => _step;
  int get written => _written;
  ImportOutcome? get outcome => _outcome;
  bool get isBusy => _phase == ImportPhase.importing;

  /// Null until there is enough to go by.
  Duration? get timeLeft {
    final review = _review;
    final since = _searchingSince;
    if (review == null || since == null) return null;
    final looked = review.matched - _foundAtOnce;
    final elapsed = _now().difference(since);
    if (looked < 5 || elapsed < const Duration(seconds: 3)) return null;
    return elapsed * ((review.rows.length - review.matched) / looked);
  }

  Future<void> openFiles(List<(String name, Uint8List bytes)> files) => _open(
    () async => ImportReader.join([
      for (final file in files)
        file.$2.length > _offThread ? await compute(_read, file) : _read(file),
    ]),
  );

  // Reading a few thousand entries takes longer than a frame.
  static const int _offThread = 512 * 1024;

  static ImportFile _read((String name, Uint8List bytes) file) =>
      ImportReader.bytes(file.$2, name: file.$1);

  Future<void> openText(String text, {ImportFormat? as}) =>
      _open(() async => ImportReader.text(text, as: as));

  Future<void> openProfile(TrackerSite site, String user) => _open(
    () async => ImportFile(
      format: ImportFormat.table,
      name: user.trim(),
      entries: await switch (site) {
        TrackerSite.aniList => _profiles.aniList(user),
        TrackerSite.kitsu => _profiles.kitsu(user),
        _ => throw ArgumentError.value(site, 'site', 'has no public lists'),
      },
    ),
  );

  Future<void> _open(Future<ImportFile> Function() read) async {
    if (_isReading) return;
    final run = ++_run;
    _isReading = true;
    _errorKey = null;
    _notify();
    try {
      final file = await read();
      if (run != _run) return;
      if (file.isEmpty && file.table == null) {
        throw const TransferException('import_no_titles');
      }
      _file = file;
      _isReading = false;
      if (file.table != null) {
        _go(ImportPhase.columns);
      } else {
        await match();
      }
    } catch (e, st) {
      if (run != _run) return;
      _logger.warning('An import source could not be read', e, st);
      _isReading = false;
      _fail(e, ImportPhase.source);
    }
  }

  void setTable(ImportTable table) {
    _file = ImportReader.table(table, name: _file?.name ?? '');
    _notify();
  }

  Future<void> match() async {
    final file = _file!;
    final run = ++_run;
    _errorKey = null;
    _dropReview();
    _go(ImportPhase.matching);
    try {
      final known = await _knownSeries();
      final account = await _readAccount();
      if (run != _run) return;
      _matcher = _newMatcher(known);
      _review = ImportReview(
        entries: file.entries,
        account: account,
        addAs: addAs,
        useFileLists: file.format != ImportFormat.mihon,
      );
      await _look(run);
    } catch (e, st) {
      if (run != _run) return;
      _logger.warning('An import could not be matched', e, st);
      _dropReview();
      _fail(e, table == null ? ImportPhase.source : ImportPhase.columns);
    }
  }

  Future<void> retryFailed() async {
    final review = _review!;
    final failed = review.of(RowKind.failed);
    if (failed.isEmpty) return;
    final run = ++_run;
    review.retrying(failed);
    _go(ImportPhase.matching);
    await _look(run, only: [for (final row in failed) row.index]);
  }

  Future<void> _look(int run, {List<int>? only}) async {
    final review = _review!;
    final done = _matcher!.run(
      _file!.entries,
      onMatch: review.setMatch,
      allowNovels: _file!.format != ImportFormat.mihon,
      only: only,
      isStale: () => run != _run,
    );
    // What the library already knows has been answered by now, without a request.
    _foundAtOnce = review.matched;
    _searchingSince = _now();
    _notify();
    await done;
    if (run != _run) return;
    _searchingSince = null;
    _go(ImportPhase.review);
  }

  /// One step back; from the source there is nowhere to go.
  void back() {
    if (isBusy) return;
    _run++;
    _isReading = false;
    _errorKey = null;
    final toColumns =
        table != null &&
        (_phase == ImportPhase.matching || _phase == ImportPhase.review);
    if (!toColumns) _file = null;
    _outcome = null;
    _dropReview();
    _go(toColumns ? ImportPhase.columns : ImportPhase.source);
  }

  Future<void> import() async {
    final plan = _review!.plan;
    if (plan.changes.isEmpty || isBusy) return;
    _errorKey = null;
    _step = ImportStep.backingUp;
    _written = 0;
    _go(ImportPhase.importing);
    try {
      _outcome = await _importer.run(
        plan,
        onStep: (step, done) {
          _step = step;
          _written = done;
          _notify();
        },
      );
      _go(ImportPhase.done);
    } catch (e, st) {
      _logger.severe('An import did not start', e, st);
      _fail(e, ImportPhase.review);
      return;
    }
    try {
      await _afterWrite?.call();
    } catch (e, st) {
      _logger.warning('The library did not refresh after an import', e, st);
    }
  }

  void _dropReview() {
    _review?.dispose();
    _review = null;
    _searchingSince = null;
  }

  void _fail(Object error, ImportPhase phase) {
    _errorKey = error is TransferException
        ? error.key
        : ErrorMessages.keyFor(error);
    _go(phase);
  }

  void _go(ImportPhase phase) {
    _phase = phase;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _run++;
    _review?.dispose();
    _profiles.dispose();
    super.dispose();
  }
}
