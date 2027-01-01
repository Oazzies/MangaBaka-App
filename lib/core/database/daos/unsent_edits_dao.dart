import 'package:drift/drift.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/database/tables/library_entries_table.dart';
import 'package:mangabaka_app/core/database/tables/series_table.dart';
import 'package:mangabaka_app/core/database/tables/unsent_edits_table.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart' as exc;
import 'package:mangabaka_app/core/logging/logging_service.dart';

part 'unsent_edits_dao.g.dart';

class UnsentEditRow {
  final UnsentEditsTableData edit;
  final SeriesTableData series;

  const UnsentEditRow({required this.edit, required this.series});
}

@DriftAccessor(tables: [UnsentEditsTable, SeriesTable, LibraryEntriesTable])
class UnsentEditsDao extends DatabaseAccessor<AppDatabase>
    with _$UnsentEditsDaoMixin {
  final _logger = LoggingService.logger;
  UnsentEditsDao(super.db);

  Future<T> _guard<T>(String message, Future<T> Function() run) async {
    try {
      return await run();
    } catch (e, st) {
      _logger.severe(message, e, st);
      throw exc.DatabaseException(
        message: message,
        originalError: e,
        stackTrace: st,
      );
    }
  }

  Future<List<UnsentEditsTableData>> all() => _guard(
    'Failed to read unsent edits',
    () => select(unsentEditsTable).get(),
  );

  Future<List<UnsentEditsTableData>> forSeries(String seriesId) => _guard(
    'Failed to read unsent edits',
    () => (select(
      unsentEditsTable,
    )..where((t) => t.seriesId.equals(seriesId))).get(),
  );

  Future<void> save(UnsentEditsTableCompanion edit) => _guard(
    'Failed to save an unsent edit',
    () => into(unsentEditsTable).insertOnConflictUpdate(edit),
  );

  Future<void> change(
    String seriesId,
    Iterable<String> fields,
    UnsentEditsTableCompanion changes,
  ) => _guard(
    'Failed to change unsent edits',
    () =>
        (update(
              unsentEditsTable,
            )..where((t) => t.seriesId.equals(seriesId) & t.field.isIn(fields)))
            .write(changes),
  );

  Future<void> remove(String seriesId, Iterable<String> fields) => _guard(
    'Failed to remove unsent edits',
    () => (delete(
      unsentEditsTable,
    )..where((t) => t.seriesId.equals(seriesId) & t.field.isIn(fields))).go(),
  );

  Future<void> removeSeries(Iterable<String> seriesIds) =>
      _guard('Failed to remove unsent edits', () async {
        for (final id in seriesIds) {
          await (delete(
            unsentEditsTable,
          )..where((t) => t.seriesId.equals(id))).go();
        }
      });

  Future<void> removeWithoutEntry() => _guard(
    'Failed to remove unsent edits',
    () =>
        (delete(unsentEditsTable)..where(
              (t) => t.seriesId.isNotInQuery(
                selectOnly(libraryEntriesTable)
                  ..addColumns([libraryEntriesTable.seriesId]),
              ),
            ))
            .go(),
  );

  /// Once [account] is known to be the one signed in: edits from before that was known are its
  /// own, and what another account left is dropped.
  Future<void> claim(String account) => _guard(
    'Failed to claim unsent edits',
    () => transaction(() async {
      await (update(unsentEditsTable)..where((t) => t.account.isNull())).write(
        UnsentEditsTableCompanion(account: Value(account)),
      );
      await (delete(
        unsentEditsTable,
      )..where((t) => t.account.equals(account).not())).go();
    }),
  );

  /// Edits of a session that ended before its account was known.
  Future<void> removeUnclaimed() => _guard(
    'Failed to remove unsent edits',
    () => (delete(unsentEditsTable)..where((t) => t.account.isNull())).go(),
  );

  Future<void> clear() => _guard(
    'Failed to remove unsent edits',
    () => delete(unsentEditsTable).go(),
  );

  /// An edit still on its way when the app was closed never got its answer.
  Future<void> markAllWaiting() => _guard(
    'Failed to change unsent edits',
    () => update(
      unsentEditsTable,
    ).write(const UnsentEditsTableCompanion(isWaiting: Value(true))),
  );

  /// Without the edits that were set back to what the server holds, oldest first.
  Stream<List<UnsentEditRow>> watchUnsent() {
    final query =
        select(unsentEditsTable).join([
            innerJoin(
              seriesTable,
              seriesTable.id.equalsExp(unsentEditsTable.seriesId),
            ),
          ])
          ..where(unsentEditsTable.value.equalsExp(unsentEditsTable.base).not())
          ..orderBy([OrderingTerm.asc(unsentEditsTable.editedAtMs)]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          UnsentEditRow(
            edit: row.readTable(unsentEditsTable),
            series: row.readTable(seriesTable),
          ),
      ],
    );
  }
}
