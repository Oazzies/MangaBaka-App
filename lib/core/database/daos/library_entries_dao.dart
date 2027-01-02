part of '../database.dart';

@DriftAccessor(tables: [LibraryEntriesTable])
class LibraryEntriesDao extends DatabaseAccessor<AppDatabase>
    with _$LibraryEntriesDaoMixin {
  final _logger = LoggingService.logger;
  LibraryEntriesDao(super.db);

  exc.DatabaseException _failure(String message, Object e, StackTrace st) {
    _logger.severe(message, e, st);
    return exc.DatabaseException(
      message: message,
      originalError: e,
      stackTrace: st,
    );
  }

  Future<T> _guard<T>(String message, Future<T> Function() run) async {
    try {
      return await run();
    } catch (e, st) {
      throw _failure(message, e, st);
    }
  }

  /// Maps an error the query raises while it is watched, not only one thrown setting it up.
  Stream<T> _guardStream<T>(String message, Stream<T> Function() run) {
    final Stream<T> source;
    try {
      source = run();
    } catch (e, st) {
      throw _failure(message, e, st);
    }
    return source.handleError(
      (Object e, StackTrace st) =>
          Error.throwWithStackTrace(_failure(message, e, st), st),
      test: (e) => e is! exc.DatabaseException,
    );
  }

  Future<Map<String, String>> libraryCoversFor(
    Iterable<String> seriesIds,
  ) => _guard('Failed to look up library series', () async {
    final ids = seriesIds.toSet().toList();
    final covers = <String, String>{};
    for (final chunk in _chunked(ids)) {
      final query =
          selectOnly(libraryEntriesTable).join([
              innerJoin(
                seriesTable,
                seriesTable.id.equalsExp(libraryEntriesTable.seriesId),
              ),
            ])
            ..addColumns([seriesTable.id, seriesTable.coverUrl])
            ..where(libraryEntriesTable.seriesId.isIn(chunk));
      for (final row in await query.get()) {
        covers[row.read(seriesTable.id)!] = row.read(seriesTable.coverUrl)!;
      }
    }
    return covers;
  });

  Future<LibraryEntryWithSeries?> getEntryBySeriesId(String seriesId) =>
      _guard('Failed to get entry by series ID', () async {
        final query = select(libraryEntriesTable).join([
          innerJoin(
            seriesTable,
            seriesTable.id.equalsExp(libraryEntriesTable.seriesId),
          ),
        ])..where(libraryEntriesTable.seriesId.equals(seriesId));

        final row = await query.getSingleOrNull();
        if (row == null) return null;
        return LibraryEntryWithSeries(
          libraryEntry: row.readTable(libraryEntriesTable),
          series: row.readTable(seriesTable),
        );
      });

  Stream<LibraryEntryWithSeries?> watchEntryWithSeries(String seriesId) =>
      _guardStream('Failed to watch entry with series', () {
        final query = select(libraryEntriesTable).join([
          innerJoin(
            seriesTable,
            seriesTable.id.equalsExp(libraryEntriesTable.seriesId),
          ),
        ])..where(libraryEntriesTable.seriesId.equals(seriesId));

        return query.watchSingleOrNull().map((row) {
          if (row == null) return null;
          return LibraryEntryWithSeries(
            libraryEntry: row.readTable(libraryEntriesTable),
            series: row.readTable(seriesTable),
          );
        });
      });

  Stream<List<LibraryEntryWithSeries>> watchAllEntriesWithSeries() =>
      _guardStream('Failed to watch all entries with series', () {
        final query = select(libraryEntriesTable).join([
          innerJoin(
            seriesTable,
            seriesTable.id.equalsExp(libraryEntriesTable.seriesId),
          ),
        ]);

        return query.watch().map((rows) {
          return rows
              .map(
                (row) => LibraryEntryWithSeries(
                  libraryEntry: row.readTable(libraryEntriesTable),
                  series: row.readTable(seriesTable),
                ),
              )
              .toList();
        });
      });

  Future<void> upsertLibraryEntries(List<api.LibraryEntry> entries) {
    if (entries.isEmpty) return Future.value();
    return _guard('Failed to upsert library entries', () async {
      await db.transaction(() async {
        final uniqueSeriesIds = {for (final e in entries) e.series.id}.toList();

        for (final chunk in _chunked(uniqueSeriesIds)) {
          await (delete(
            db.libraryEntriesTable,
          )..where((t) => t.seriesId.isIn(chunk))).go();
        }

        await db.batch((batch) {
          batch.insertAll(
            db.libraryEntriesTable,
            entries.map(
              (e) => LibraryEntriesTableCompanion.insert(
                id: e.id,
                state: e.state,
                note: Value(e.note),
                progressChapter: Value(e.progressChapter),
                progressVolume: Value(e.progressVolume),
                numberOfRereads: Value(e.numberOfRereads),
                rating: Value(e.rating),
                priority: Value(e.priority),
                seriesId: e.series.id,
                createdAtMs: Value(e.createdAt?.millisecondsSinceEpoch),
                updatedAtMs: Value(e.updatedAt?.millisecondsSinceEpoch),
              ),
            ),
            mode: InsertMode.insertOrReplace,
          );
        });
      });
    });
  }

  Future<void> applyFeedChanges({
    required List<Map<String, dynamic>> upserts,
    required List<String> deletedSeriesIds,
  }) {
    if (upserts.isEmpty && deletedSeriesIds.isEmpty) return Future.value();
    const asInt = api.LibraryEntry.asInt;
    int? asMs(Object? v) =>
        v is String ? DateTime.tryParse(v)?.millisecondsSinceEpoch : null;
    return _guard('Failed to apply library changes', () async {
      await db.transaction(() async {
        final replaced = [
          ...deletedSeriesIds,
          for (final e in upserts) e['series_id'].toString(),
        ];
        for (final chunk in _chunked(replaced)) {
          await (delete(
            db.libraryEntriesTable,
          )..where((t) => t.seriesId.isIn(chunk))).go();
        }
        await db.batch((batch) {
          batch.insertAll(db.libraryEntriesTable, [
            for (final e in upserts)
              LibraryEntriesTableCompanion.insert(
                id: e['id'].toString(),
                state: e['state']?.toString() ?? '',
                note: Value(e['note']?.toString()),
                progressChapter: Value(asInt(e['progress_chapter'])),
                progressVolume: Value(asInt(e['progress_volume'])),
                numberOfRereads: Value(asInt(e['number_of_rereads'])),
                rating: Value(asInt(e['rating'])),
                priority: Value(asInt(e['priority'])),
                seriesId: e['series_id'].toString(),
                createdAtMs: Value(asMs(e['created_at'])),
                updatedAtMs: Value(asMs(e['updated_at'])),
              ),
          ], mode: InsertMode.insertOrReplace);
        });
      });
    });
  }

  Future<void> editEntry(
    String seriesId,
    LibraryEntriesTableCompanion changes,
  ) => _guard('Failed to update library entry', () async {
    await (update(
      libraryEntriesTable,
    )..where((t) => t.seriesId.equals(seriesId))).write(changes);
  });

  Future<void> deleteEntry(String seriesId) =>
      _guard('Failed to delete entry', () async {
        await (delete(
          libraryEntriesTable,
        )..where((tbl) => tbl.seriesId.equals(seriesId))).go();
      });

  Future<void> deleteEntriesNotIn(List<String> validIds) =>
      _guard('Failed to delete stale entries', () async {
        final validSet = validIds.toSet();
        final query = selectOnly(libraryEntriesTable)
          ..addColumns([libraryEntriesTable.id]);
        final allIds = await query
            .map((row) => row.read(libraryEntriesTable.id)!)
            .get();

        final toDelete = allIds.where((id) => !validSet.contains(id)).toList();
        if (toDelete.isEmpty) return;

        await db.transaction(() async {
          for (final chunk in _chunked(toDelete)) {
            await (delete(
              libraryEntriesTable,
            )..where((t) => t.id.isIn(chunk))).go();
          }
        });
      });

  Future<void> deleteAllEntries() =>
      _guard('Failed to delete all entries', () async {
        await delete(libraryEntriesTable).go();
      });
}

/// SQLite caps bound variables, so long `isIn` lists go in slices.
Iterable<List<T>> _chunked<T>(List<T> items, [int size = 500]) sync* {
  for (var i = 0; i < items.length; i += size) {
    yield items.sublist(i, i + size > items.length ? items.length : i + size);
  }
}
