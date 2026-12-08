import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:mangabaka_app/core/database/app_data_location.dart';
import 'package:mangabaka_app/core/logging/log_redactor.dart';
import 'package:path/path.dart' as p;

class LoggingService {
  static final Logger _logger = Logger('MangaBakaApp');
  static final ListQueue<String> _logBuffer = ListQueue<String>();
  static const int _maxLogs = 1000;
  static const int _defaultMaxLogFileBytes = 10 * 1024 * 1024;

  @visibleForTesting
  static int maxLogFileBytes = _defaultMaxLogFileBytes;
  static const Duration _flushInterval = Duration(seconds: 2);

  static File? _logFile;
  static int _logFileBytes = 0;
  static StreamSubscription<LogRecord>? _subscription;
  static Timer? _flushTimer;

  // Flushed in batches: a synchronous disk flush per record was a real performance drain.
  static final Queue<String> _pendingWrites = Queue<String>();

  // Single writer, so concurrent flushes never interleave on the file handle.
  static Future<void> _writeChain = Future<void>.value();

  @visibleForTesting
  static void resetForTesting() {
    _logBuffer.clear();
    _pendingWrites.clear();
    _flushTimer?.cancel();
    _flushTimer = null;
    _subscription?.cancel();
    _subscription = null;
    _writeChain = Future<void>.value();
    _logFile = null;
    _logFileBytes = 0;
    maxLogFileBytes = _defaultMaxLogFileBytes;
  }

  static Future<void> setup() async {
    // FINE traces every request; in release it only bloats a file users are asked to share.
    Logger.root.level = kReleaseMode ? Level.INFO : Level.ALL;

    try {
      final directory = await AppDataLocation.directoryFor(
        AppDataLocation.logFiles,
      );
      final file = File(p.join(directory.path, AppDataLocation.logFiles.first));
      _logFile = file;
      _logFileBytes = await file.exists() ? await file.length() : 0;
      if (_logFileBytes > maxLogFileBytes) {
        await file.writeAsString('');
        _logFileBytes = 0;
      }
    } catch (e, st) {
      if (kDebugMode) {
        developer.log(
          'Failed to initialize log file: $e',
          name: 'MangaBakaApp',
          error: e,
          stackTrace: st,
        );
      }
    }

    // setup() can run more than once; re-subscribing duplicated every log line.
    _subscription ??= Logger.root.onRecord.listen(_onRecord);
    _flushTimer ??= Timer.periodic(_flushInterval, (_) => _flush());
  }

  static void _onRecord(LogRecord record) {
    final buffer = StringBuffer()
      ..write('[${record.level.name}] ${record.time}: ${record.message}');
    if (record.error != null) buffer.write('\nError: ${record.error}');
    if (record.stackTrace != null) {
      buffer.write('\nStackTrace: ${record.stackTrace}');
    }
    // Before console, viewer and file alike: all three end up in shared bug reports.
    final logMessage = LogRedactor.redact(buffer.toString());

    // Profile builds only ever run from `flutter run`, where console logs aid field diagnosis.
    if (kDebugMode || kProfileMode) {
      developer.log(
        logMessage,
        name: 'MangaBakaApp',
        level: record.level.value,
      );
    }

    _logBuffer.add(logMessage);
    if (_logBuffer.length > _maxLogs) {
      _logBuffer.removeFirst();
    }

    if (_logFile != null) {
      _pendingWrites.add(logMessage);
    }
  }

  static Future<void> _flush() {
    if (_logFile == null || _pendingWrites.isEmpty) return Future<void>.value();

    final payload = '${_pendingWrites.join('\n')}\n';
    _pendingWrites.clear();
    final bytes = utf8.encode(payload).length;

    _writeChain = _writeChain.then((_) async {
      final file = _logFile;
      if (file == null) return;
      try {
        // Starts over rather than growing past the cap in a long session.
        final overflow = _logFileBytes + bytes > maxLogFileBytes;
        await file.writeAsString(
          payload,
          mode: overflow ? FileMode.write : FileMode.append,
        );
        _logFileBytes = overflow ? bytes : _logFileBytes + bytes;
      } catch (e, st) {
        if (kDebugMode) {
          developer.log(
            'Failed to write to log file: $e',
            name: 'MangaBakaApp',
            error: e,
            stackTrace: st,
          );
        }
      }
    });
    return _writeChain;
  }

  static Logger get logger => _logger;
  static List<String> get logs => List.unmodifiable(_logBuffer);

  static Future<void> flush() => _flush();

  static Future<void> clearLogs() async {
    _logBuffer.clear();
    _pendingWrites.clear();
    final file = _logFile;
    if (file == null) return;
    // Queued on the write chain, so a flush already underway cannot land after the truncate.
    _writeChain = _writeChain.then((_) async {
      try {
        await file.writeAsString('');
        _logFileBytes = 0;
      } catch (e, st) {
        if (kDebugMode) {
          developer.log(
            'Failed to clear log file: $e',
            name: 'MangaBakaApp',
            error: e,
            stackTrace: st,
          );
        }
      }
    });
    await _writeChain;
  }

  static Future<String?> getLogFilePath() async {
    // The caller reads the file next, so buffered lines must be on disk.
    await flush();
    return _logFile?.path;
  }
}
