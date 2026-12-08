import 'dart:convert';
import 'dart:io';
import 'package:mangabaka_app/core/database/app_data_location.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart' as exc;
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:mangabaka_app/features/library/models/library_entry.dart'
    as api;
import 'package:mangabaka_app/features/series/models/series.dart' as api;

import 'package:mangabaka_app/core/database/tables/series_table.dart';
import 'package:mangabaka_app/core/database/tables/library_entries_table.dart';
import 'package:mangabaka_app/core/database/tables/library_lists_table.dart';

export 'daos/library_entry_edits.dart';

part 'database.g.dart';
part 'daos/series_dao.dart';
part 'daos/library_entries_dao.dart';
part 'daos/library_lists_dao.dart';

class LibraryEntryWithSeries {
  final LibraryEntriesTableData libraryEntry;
  final SeriesTableData series;

  LibraryEntryWithSeries({required this.libraryEntry, required this.series});
}

@DriftDatabase(
  tables: [
    SeriesTable,
    LibraryEntriesTable,
    LibraryListsTable,
    LibraryListEntriesTable,
  ],
  daos: [SeriesDao, LibraryEntriesDao, LibraryListsDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 5;

  static final Index _listEntriesSeriesIndex = Index(
    'library_list_entries_series_idx',
    'CREATE INDEX IF NOT EXISTS library_list_entries_series_idx ON library_list_entries_table (series_id)',
  );

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (m) async {
        await m.createAll();
        // Drift does not pick up the tables' custom indexes getter, so create them here.
        await m.createIndex(
          Index(
            'series_title_idx',
            'CREATE INDEX IF NOT EXISTS series_title_idx ON series_table (title)',
          ),
        );
        await m.createIndex(
          Index(
            'library_series_idx',
            'CREATE INDEX IF NOT EXISTS library_series_idx ON library_entries_table (series_id)',
          ),
        );
        await m.createIndex(
          Index(
            'library_state_idx',
            'CREATE INDEX IF NOT EXISTS library_state_idx ON library_entries_table (state)',
          ),
        );
        await m.createIndex(_listEntriesSeriesIndex);
      },
      onUpgrade: (m, from, to) async {
        // Checks the real schema, not the version, so skip-upgrades (v1 -> v4) and inconsistencies heal.

        try {
          final tables = await customSelect(
            "SELECT name FROM sqlite_master WHERE type='table'",
          ).get();
          final tableNames = tables
              .map((row) => row.read<String>('name'))
              .toSet();

          if (!tableNames.contains('series_table')) {
            await m.createTable(seriesTable);
          }
          if (!tableNames.contains('library_entries_table')) {
            await m.createTable(libraryEntriesTable);
          }
          if (!tableNames.contains('library_lists_table')) {
            await m.createTable(libraryListsTable);
          }
          if (!tableNames.contains('library_list_entries_table')) {
            await m.createTable(libraryListEntriesTable);
          }
          await m.createIndex(_listEntriesSeriesIndex);

          await m.createIndex(
            Index(
              'series_title_idx',
              'CREATE INDEX IF NOT EXISTS series_title_idx ON series_table (title)',
            ),
          );
          await m.createIndex(
            Index(
              'library_series_idx',
              'CREATE INDEX IF NOT EXISTS library_series_idx ON library_entries_table (series_id)',
            ),
          );
          await m.createIndex(
            Index(
              'library_state_idx',
              'CREATE INDEX IF NOT EXISTS library_state_idx ON library_entries_table (state)',
            ),
          );

          final seriesColumns = await customSelect(
            'PRAGMA table_info("series_table")',
          ).get();
          final seriesColumnNames = seriesColumns
              .map((row) => row.data['name'] as String)
              .toSet();

          final libraryColumns = await customSelect(
            'PRAGMA table_info("library_entries_table")',
          ).get();
          final libraryColumnNames = libraryColumns
              .map((row) => row.data['name'] as String)
              .toSet();

          Future<void> addIfMissing(
            GeneratedColumn col,
            TableInfo table,
            Set<String> existing,
          ) async {
            if (!existing.contains(col.name)) {
              // SQLite cannot ADD a NOT NULL column without a SQL default; fail loudly instead.
              if (!col.$nullable && col.defaultValue == null) {
                throw StateError(
                  'Migration cannot add ${table.actualTableName}.${col.name}: '
                  'NOT NULL without a default',
                );
              }
              await m.addColumn(table, col);
              LoggingService.logger.info(
                'Migration: Added column ${col.name} to ${table.actualTableName}.',
              );
            }
          }

          for (final col in <GeneratedColumn>[
            seriesTable.state,
            seriesTable.mergedWith,
            seriesTable.title,
            seriesTable.nativeTitle,
            seriesTable.romanizedTitle,
            seriesTable.secondaryTitles,
            seriesTable.coverUrl,
            seriesTable.authors,
            seriesTable.artists,
            seriesTable.description,
            seriesTable.year,
            seriesTable.published,
            seriesTable.status,
            seriesTable.isLicensed,
            seriesTable.hasAnime,
            seriesTable.anime,
            seriesTable.contentRating,
            seriesTable.type,
            seriesTable.rating,
            seriesTable.finalVolume,
            seriesTable.totalChapters,
            seriesTable.links,
            seriesTable.publishers,
            seriesTable.genres,
            seriesTable.tags,
            seriesTable.lastUpdated,
            seriesTable.relationships,
            seriesTable.source,
          ]) {
            await addIfMissing(col, seriesTable, seriesColumnNames);
          }

          for (final col in <GeneratedColumn>[
            libraryEntriesTable.state,
            libraryEntriesTable.note,
            libraryEntriesTable.progressChapter,
            libraryEntriesTable.progressVolume,
            libraryEntriesTable.numberOfRereads,
            libraryEntriesTable.rating,
            libraryEntriesTable.seriesId,
            libraryEntriesTable.createdAtMs,
            libraryEntriesTable.updatedAtMs,
          ]) {
            await addIfMissing(col, libraryEntriesTable, libraryColumnNames);
          }
        } catch (e, st) {
          LoggingService.logger.severe(
            'Critical failure during database migration',
            e,
            st,
          );
          rethrow;
        }
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
        await customStatement('PRAGMA journal_mode = WAL');
        await customStatement('PRAGMA synchronous = NORMAL');
      },
    );
  }

  AppDatabase() : super(_openConnection());

  static LazyDatabase _openConnection() {
    final logger = LoggingService.logger;
    return LazyDatabase(() async {
      try {
        final dbFolder = await AppDataLocation.directoryFor(
          AppDataLocation.databaseFiles,
        );
        final file = File(
          p.join(dbFolder.path, AppDataLocation.databaseFiles.first),
        );
        return NativeDatabase.createInBackground(file);
      } catch (e, st) {
        logger.severe('Failed to open database connection', e, st);
        throw exc.DatabaseException(
          message: 'Failed to open database connection',
          originalError: e,
          stackTrace: st,
        );
      }
    });
  }
}
