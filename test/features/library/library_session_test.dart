import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/controllers/library_session.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

class _Auth extends ChangeNotifier with Fake implements ProfileAuthService {
  @override
  bool get isLoggedIn => true;
}

class _Library extends Fake implements LibraryService {
  bool incomplete = true;
  bool importFails = false;

  @override
  final ValueNotifier<LibrarySyncStatus> syncStatus = ValueNotifier(
    const LibrarySyncStatus(),
  );

  @override
  Stream<List<LibraryEntry>> watchEntriesFromDb() => const Stream.empty();

  @override
  Future<void> performInitialSyncIfNeeded() async {}

  @override
  Future<bool> isLibraryIncomplete() async => incomplete;

  @override
  Future<void> syncLibrary({String? state, bool deep = false}) async {
    incomplete = false;
  }

  @override
  Future<void> importFullLibrary() async {
    if (importFails) throw StateError('offline');
    incomplete = false;
  }
}

void main() {
  late _Library library;
  late LibrarySession session;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    library = _Library();
    session = LibrarySession(
      onEntries: (_) {},
      auth: _Auth(),
      library: library,
    );
    await pumpEventQueue();
  });

  tearDown(() async {
    session.dispose();
    await resetServiceLocator();
  });

  test('a refresh that completes the library clears the banner', () async {
    expect(session.isIncomplete, isTrue);

    await session.refresh();

    expect(session.isIncomplete, isFalse);
  });

  test('a full import that completes the library clears the banner', () async {
    await session.importFullLibrary();

    expect(session.isIncomplete, isFalse);
  });

  test('a failed full import is caught and keeps the banner', () async {
    library.importFails = true;

    await session.importFullLibrary();

    expect(session.isIncomplete, isTrue);
  });

  test('a sync started on another screen clears the banner', () async {
    library.syncStatus.value = const LibrarySyncStatus(isSyncing: true);
    library.incomplete = false;
    library.syncStatus.value = const LibrarySyncStatus();
    await pumpEventQueue();

    expect(session.isIncomplete, isFalse);
  });
}
