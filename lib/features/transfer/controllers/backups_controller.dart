import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/services/backup_store.dart';
import 'package:mangabaka_app/features/transfer/services/library_importer.dart';

/// The backups on this device and taking an import back with one.
class BackupsController extends ChangeNotifier {
  BackupsController({
    required BackupStore store,
    required LibraryImporter importer,
    Future<void> Function()? afterWrite,
  }) : _store = store,
       _importer = importer,
       _afterWrite = afterWrite;

  static final _logger = LoggingService.logger;

  final BackupStore _store;
  final LibraryImporter _importer;
  final Future<void> Function()? _afterWrite;

  List<BackupInfo> _items = const [];
  bool _isUndoing = false;
  String? _errorKey;
  bool _disposed = false;

  /// Newest first.
  List<BackupInfo> get items => _items;
  bool get isUndoing => _isUndoing;
  String? get errorKey => _errorKey;

  Future<void> load() async {
    try {
      _items = await _store.list();
    } catch (e, st) {
      _logger.warning('Could not list the backups', e, st);
    }
    _notify();
  }

  /// Null when it failed, with the reason in [errorKey].
  Future<UndoOutcome?> undo(String id) async {
    if (_isUndoing) return null;
    _isUndoing = true;
    _errorKey = null;
    _notify();
    UndoOutcome? outcome;
    try {
      outcome = await _importer.undo(id);
    } catch (e, st) {
      _logger.severe('An import could not be undone', e, st);
      _errorKey = e is TransferException ? e.key : ErrorMessages.keyFor(e);
    }
    _isUndoing = false;
    await load();
    try {
      await _afterWrite?.call();
    } catch (e, st) {
      _logger.warning('The library did not refresh after an undo', e, st);
    }
    return outcome;
  }

  Future<(String name, Uint8List bytes)> read(BackupInfo backup) async => (
    'mangabaka-backup-${backup.at.toIso8601String().split('T').first}.json',
    await (await _store.file(backup.id)).readAsBytes(),
  );

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
