import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// On Windows and Linux the documents folder is the user's own (often OneDrive-synced), so app
/// data lives in the support folder; older builds wrote to documents and are moved once.
abstract final class AppDataLocation {
  static const databaseFiles = [
    'manga_db.sqlite',
    'manga_db.sqlite-wal',
    'manga_db.sqlite-shm',
  ];
  static const logFiles = ['app_logs.txt'];

  static const _staging = '.moving';

  static Future<File> databaseFile() async {
    final dir = await directoryFor(databaseFiles);
    return File(p.join(dir.path, databaseFiles.first));
  }

  static Future<Directory> directoryFor(List<String> files) async {
    final legacy = await getApplicationDocumentsDirectory();
    if (!Platform.isWindows && !Platform.isLinux) return legacy;
    try {
      final support = await getApplicationSupportDirectory();
      return await migrate(from: legacy, to: support, files: files);
    } catch (e, st) {
      LoggingService.logger.warning(
        'Could not resolve the app data folder',
        e,
        st,
      );
      return legacy;
    }
  }

  /// [files] starts with the primary file; the rest (WAL, SHM) only travel with it.
  /// Returns the folder to use: [from] whenever the move did not complete.
  @visibleForTesting
  static Future<Directory> migrate({
    required Directory from,
    required Directory to,
    required List<String> files,
  }) async {
    await to.create(recursive: true);
    if (p.equals(from.path, to.path)) return to;
    final primary = files.first;
    if (File(p.join(to.path, primary)).existsSync()) return to;
    if (!File(p.join(from.path, primary)).existsSync()) return to;

    final present = [
      for (final name in files)
        if (File(p.join(from.path, name)).existsSync()) name,
    ];
    try {
      for (final name in files) {
        await _deleteIfExists(File(p.join(to.path, name)));
      }
      for (final name in present) {
        await File(
          p.join(from.path, name),
        ).copy(p.join(to.path, '$name$_staging'));
      }
      // The primary goes last: its presence is what marks the move as done.
      for (final name in present.reversed) {
        await File(
          p.join(to.path, '$name$_staging'),
        ).rename(p.join(to.path, name));
      }
    } catch (e, st) {
      LoggingService.logger.warning(
        'Could not move $primary to the app data folder; keeping the old one',
        e,
        st,
      );
      for (final name in files) {
        await _deleteIfExists(File(p.join(to.path, '$name$_staging')));
        await _deleteIfExists(File(p.join(to.path, name)));
      }
      return from;
    }

    for (final name in present) {
      await _deleteIfExists(File(p.join(from.path, name)));
    }
    LoggingService.logger.info('Moved $primary to the app data folder');
    return to;
  }

  static Future<void> _deleteIfExists(File file) async {
    try {
      if (file.existsSync()) await file.delete();
    } catch (e) {
      LoggingService.logger.fine(
        'Could not delete ${p.basename(file.path)}: $e',
      );
    }
  }
}
