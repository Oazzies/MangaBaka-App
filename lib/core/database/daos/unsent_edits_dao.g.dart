// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'unsent_edits_dao.dart';

// ignore_for_file: type=lint
mixin _$UnsentEditsDaoMixin on DatabaseAccessor<AppDatabase> {
  $UnsentEditsTableTable get unsentEditsTable =>
      attachedDatabase.unsentEditsTable;
  $SeriesTableTable get seriesTable => attachedDatabase.seriesTable;
  $LibraryEntriesTableTable get libraryEntriesTable =>
      attachedDatabase.libraryEntriesTable;
  UnsentEditsDaoManager get managers => UnsentEditsDaoManager(this);
}

class UnsentEditsDaoManager {
  final _$UnsentEditsDaoMixin _db;
  UnsentEditsDaoManager(this._db);
  $$UnsentEditsTableTableTableManager get unsentEditsTable =>
      $$UnsentEditsTableTableTableManager(
        _db.attachedDatabase,
        _db.unsentEditsTable,
      );
  $$SeriesTableTableTableManager get seriesTable =>
      $$SeriesTableTableTableManager(_db.attachedDatabase, _db.seriesTable);
  $$LibraryEntriesTableTableTableManager get libraryEntriesTable =>
      $$LibraryEntriesTableTableTableManager(
        _db.attachedDatabase,
        _db.libraryEntriesTable,
      );
}
