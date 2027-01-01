import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';

import '../library_crud_test_harness.dart';
import '../library_feed_fake.dart';

/// A library in sync with a server that can go out of reach, as a phone in a tunnel.
class OfflineHarness {
  final crud = LibraryCrudTestHarness();
  late LibraryFeedFake server;
  final puts = <(String, String)>[];

  /// Answers a write instead of the server; null leaves it to the server.
  http.Response? Function(http.Request request)? answers;
  bool isOffline = false;

  LibraryService get library => crud.service;
  AppDatabase get db => crud.db;

  Future<void> setUp() async {
    server = await LibraryFeedFake.synced(crud);
    server.page = null;
    puts.clear();
    answers = null;
    isOffline = false;
  }

  Future<void> tearDown() => crud.tearDown();

  Future<T> run<T>(Future<T> Function() body) => crud.withServer(forward, body);

  Future<http.Response> forward(http.Request r) {
    if (isOffline) throw const SocketException('Failed host lookup');
    if (r.method == 'PUT') {
      puts.add((r.url.pathSegments.last, r.body));
      final answer = answers?.call(r);
      if (answer != null) return Future.value(answer);
    }
    return server.call(r);
  }

  Future<void> offline(Future<void> Function() edit) async {
    isOffline = true;
    await run(edit);
    isOffline = false;
  }

  /// A change made on the website, [later] or earlier than the edits on the device.
  void onWebsite(Map<String, Object?> changes, {required bool later}) {
    final at = DateTime.now().toUtc().add(Duration(hours: later ? 1 : -1));
    server.entries[42]!
      ..addAll(changes)
      ..['updated_at'] = at.toIso8601String();
  }

  /// As on the next start or the return of the connection.
  Future<void> reconnect() => run(() async {
    await library.syncLibrary();
    await library.waitingEditsDone;
  });

  Future<Map<String, Object?>> shown() async {
    final entry = await crud.entryFor('42');
    return {
      for (final field in libraryEdits.keys) field: heldField(entry, field),
    };
  }

  Map<String, Object?> get onServer => {
    for (final field in libraryEdits.keys) field: server.entries[42]?[field],
  };

  Future<List<String>> unsent() async => [
    for (final edit in await db.unsentEditsDao.all()) edit.field,
  ];
}
