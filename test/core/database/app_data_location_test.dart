import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/app_data_location.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late Directory from;
  late Directory to;
  const files = AppDataLocation.databaseFiles;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('app_data_location');
    from = Directory(p.join(root.path, 'documents'))..createSync();
    to = Directory(p.join(root.path, 'support'));
  });

  tearDown(() => root.delete(recursive: true));

  File at(Directory dir, String name) => File(p.join(dir.path, name));

  Future<Directory> migrate() =>
      AppDataLocation.migrate(from: from, to: to, files: files);

  test('moves the database with its WAL and SHM files', () async {
    for (final name in files) {
      at(from, name).writeAsStringSync('content of $name');
    }

    final dir = await migrate();

    expect(dir.path, to.path);
    for (final name in files) {
      expect(at(to, name).readAsStringSync(), 'content of $name');
      expect(at(from, name).existsSync(), isFalse);
    }
  });

  test('uses the new folder on a fresh install', () async {
    final dir = await migrate();

    expect(dir.path, to.path);
    expect(to.existsSync(), isTrue);
  });

  test('keeps a database already in the new folder', () async {
    to.createSync();
    at(to, files.first).writeAsStringSync('new');
    at(from, files.first).writeAsStringSync('old');

    final dir = await migrate();

    expect(dir.path, to.path);
    expect(at(to, files.first).readAsStringSync(), 'new');
    expect(at(from, files.first).existsSync(), isTrue);
  });

  test(
    'drops a stale WAL left in the new folder by an interrupted move',
    () async {
      to.createSync();
      at(to, files[1]).writeAsStringSync('stale wal');
      at(from, files.first).writeAsStringSync('db');

      await migrate();

      expect(at(to, files.first).readAsStringSync(), 'db');
      expect(at(to, files[1]).existsSync(), isFalse);
    },
  );

  test('keeps using the old folder when the move fails', () async {
    at(from, files.first).writeAsStringSync('db');
    at(from, files[1]).writeAsStringSync('wal');
    to.createSync();
    // A directory where the staged copy should go makes the copy fail.
    Directory(p.join(to.path, '${files[1]}.moving')).createSync();

    final dir = await migrate();

    expect(dir.path, from.path);
    expect(at(from, files.first).readAsStringSync(), 'db');
    expect(at(from, files[1]).readAsStringSync(), 'wal');
    expect(at(to, files.first).existsSync(), isFalse);
  });

  group('directoryFor', () {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final desktop = Platform.isLinux || Platform.isWindows;

    void serve(Map<String, String?> paths) {
      TestWidgetsFlutterBinding.ensureInitialized();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (call) async => paths[call.method],
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
    }

    test('without a documents folder the support folder is used', () async {
      serve({'getApplicationSupportDirectory': to.path});

      final dir = await AppDataLocation.directoryFor(files);

      expect(dir.path, to.path);
      expect(to.existsSync(), isTrue);
    }, skip: !desktop);

    test('without a support folder the documents folder is used', () async {
      serve({'getApplicationDocumentsDirectory': from.path});

      final dir = await AppDataLocation.directoryFor(files);

      expect(dir.path, from.path);
    }, skip: !desktop);
  });
}
