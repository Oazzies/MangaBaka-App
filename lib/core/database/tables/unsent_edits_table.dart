import 'package:drift/drift.dart';

/// A change to a library entry the server has not accepted yet, one row per field. Values are JSON.
/// No foreign keys: a row outlives its entry while the library is fetched again.
class UnsentEditsTable extends Table {
  TextColumn get seriesId => text()();
  TextColumn get field => text()();
  TextColumn get value => text()();

  /// What the server was last known to hold.
  TextColumn get base => text()();

  /// The last value sent, which may have arrived although no answer came back.
  TextColumn get sent => text().nullable()();
  IntColumn get editedAtMs => integer()();

  /// The entry's updated_at from before the edit.
  IntColumn get baseUpdatedAtMs => integer().nullable()();

  /// False while the edit is on its way for the first time.
  BoolColumn get isWaiting => boolean().withDefault(const Constant(false))();
  TextColumn get account => text().nullable()();

  @override
  Set<Column> get primaryKey => {seriesId, field};
}
