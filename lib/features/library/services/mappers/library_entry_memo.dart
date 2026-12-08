import 'package:mangabaka_app/core/database/database.dart' as db;
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/mappers/db_to_api_mapper.dart';

/// Every write re-emits the whole library; a row equal to last time keeps the very same
/// [LibraryEntry], so mapping is paid only for rows that changed.
class LibraryEntryMemo {
  Map<String, (db.LibraryEntryWithSeries, LibraryEntry)> _last = {};

  List<LibraryEntry> map(List<db.LibraryEntryWithSeries> rows) {
    final next = <String, (db.LibraryEntryWithSeries, LibraryEntry)>{};
    final out = <LibraryEntry>[];
    for (final row in rows) {
      final id = row.libraryEntry.seriesId;
      final previous = _last[id];
      final entry =
          previous != null &&
              previous.$1.libraryEntry == row.libraryEntry &&
              previous.$1.series == row.series
          ? previous.$2
          : DbToApiMapper.libraryEntryFromDb(row);
      next[id] = (row, entry);
      out.add(entry);
    }
    _last = next;
    return out;
  }
}
