import 'package:drift/drift.dart';

/// SQLite cannot ADD a NOT NULL column without a SQL default to a table that has rows.
void ensureAddable(GeneratedColumn column, TableInfo table) {
  if (column.$nullable || column.defaultValue != null) return;
  throw StateError(
    'Migration cannot add ${table.actualTableName}.${column.name}: '
    'NOT NULL without a default',
  );
}
