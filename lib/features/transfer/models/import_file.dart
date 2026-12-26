import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_table.dart';
import 'package:mangabaka_app/features/transfer/services/readers/mihon_backup.dart';

/// What was read from a file, pasted text or another site, before anything is matched.
class ImportFile {
  const ImportFile({
    required this.format,
    required this.entries,
    this.name = '',
    this.table,
    this.mihon,
  });

  final ImportFormat format;
  final List<ImportEntry> entries;
  final String name;

  /// Only for [ImportFormat.table], whose columns the user may correct.
  final ImportTable? table;

  /// Only for [ImportFormat.mihon], which can be handed back with tracking added.
  final MihonBackup? mihon;

  bool get isEmpty => entries.isEmpty;
}
