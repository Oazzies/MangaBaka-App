import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  const MethodChannel channel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() async {
    LoggingService.resetForTesting();
    tempDir = await Directory.systemTemp.createTemp('logging_test');
    
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (MethodCall methodCall) async {
        if (methodCall.method == 'getApplicationDocumentsDirectory' || 
            methodCall.method == 'getApplicationSupportDirectory') {
          return tempDir.path;
        }
        return null;
      },
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('LoggingService', () {
    test('setup initializes log file', () async {
      await LoggingService.setup();
      LoggingService.logger.info('Initial log');
      await Future.delayed(const Duration(milliseconds: 100));
      
      final logFilePath = await LoggingService.getLogFilePath();
      expect(logFilePath, isNotNull);
      
      final logFile = File(logFilePath!);
      expect(await logFile.exists(), true);
    });

    test('logging messages adds to buffer and file', () async {
      await LoggingService.setup();
      
      LoggingService.logger.info('Test log message');
      
      await Future.delayed(const Duration(milliseconds: 100));
      
      expect(LoggingService.logs.any((l) => l.contains('Test log message')), true);
      
      final logFilePath = await LoggingService.getLogFilePath();
      final content = await File(logFilePath!).readAsString();
      expect(content.contains('Test log message'), true);
    });

    test('clearLogs empties the file even with a flush underway', () async {
      await LoggingService.setup();
      LoggingService.logger.info('Written just before the clear');

      final flushing = LoggingService.flush();
      await LoggingService.clearLogs();
      await flushing;

      final logFilePath = await LoggingService.getLogFilePath();
      expect(await File(logFilePath!).readAsString(), isEmpty);
    });

    test('starts the file over once it would pass the size cap', () async {
      await LoggingService.setup();
      LoggingService.maxLogFileBytes = 400;

      for (var i = 0; i < 20; i++) {
        LoggingService.logger.info('line $i ${'x' * 40}');
        await LoggingService.flush();
      }

      final logFilePath = await LoggingService.getLogFilePath();
      final length = await File(logFilePath!).length();
      expect(length, lessThanOrEqualTo(400));
      expect(await File(logFilePath).readAsString(), contains('line 19'));
    });

    test('clearLogs clears both buffer and file', () async {
      await LoggingService.setup();
      LoggingService.logger.info('Message to clear');
      await Future.delayed(const Duration(milliseconds: 100));
      
      await LoggingService.clearLogs();
      
      expect(LoggingService.logs, isEmpty);
      
      final logFilePath = await LoggingService.getLogFilePath();
      final content = await File(logFilePath!).readAsString();
      expect(content, isEmpty);
    });
  });
}
