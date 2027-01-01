import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_service.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/library/models/waiting_edit.dart';
import 'package:mangabaka_app/features/library/services/edits/waiting_edits.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/snapshot_service.dart';

import 'fixtures.dart';

class FakeAuth extends ChangeNotifier with Fake implements ProfileAuthService {
  final bool signedIn;
  final MbProfile _profile = Fixtures.profile();

  FakeAuth({required this.signedIn});

  @override
  final ValueNotifier<bool> awaitingBrowser = ValueNotifier(false);

  @override
  Future<void> init() async {}

  @override
  bool get isLoggedIn => signedIn;

  @override
  bool get hasStackScopes => signedIn;

  @override
  bool hasScopes(Iterable<String> required) => signedIn;

  @override
  MbProfile? get cachedProfile => signedIn ? _profile : null;

  @override
  Future<MbProfile> fetchProfile({bool forceRefresh = false}) async => _profile;

  @override
  Future<String> getValidAccessToken() async => 'token';

  @override
  Future<http.Response> sendAuthorized(
    Future<http.Response> Function(String token) send,
  ) => send('token');

  @override
  Future<void> login() async {}

  @override
  Future<void> logout() async {}
}

class FakeWaitingEdits extends Fake implements WaitingEdits {
  Future<void> Function() onSend = () async {};
  int sends = 0;

  @override
  final ValueNotifier<List<WaitingEdit>> list = ValueNotifier(const []);

  @override
  final ValueNotifier<int> unsent = ValueNotifier(0);

  @override
  bool isSettled = true;

  @override
  Stream<EditNotice> notices = const Stream.empty();

  @override
  Future<void> sendNow() {
    sends++;
    return onSend();
  }

  @override
  Future<void> sendAll() => sendNow();
}

class FakeLibrary extends Fake implements LibraryService {
  final List<LibraryEntry> entries;

  FakeLibrary(this.entries);

  @override
  final FakeWaitingEdits waitingEdits = FakeWaitingEdits();

  @override
  AppDatabase get database => getIt<AppDatabase>();

  @override
  ProfileAuthService get auth => getIt<ProfileAuthService>();

  @override
  AuthorizedApi get authorizedApi => AuthorizedApi(auth: () => auth);

  final ValueNotifier<LibrarySyncStatus> _status = ValueNotifier(
    const LibrarySyncStatus(),
  );

  @override
  ValueNotifier<LibrarySyncStatus> get syncStatus => _status;

  // Stream.multi: the screen and its search bar each listen to the stream.
  @override
  Stream<List<LibraryEntry>> watchEntriesFromDb() =>
      Stream.multi((c) => c.add(entries));

  @override
  Stream<LibraryEntry?> watchEntryFromDb(String seriesId) => Stream.multi(
    (c) => c.add(entries.where((e) => e.series.id == seriesId).firstOrNull),
  );

  @override
  Future<void> performInitialSyncIfNeeded() async {}

  @override
  Future<bool> isLibraryIncomplete() async => false;

  @override
  Future<void> syncLibrary({String? state, bool deep = false}) async {}

  @override
  Future<void> importFullLibrary() async {}
}

/// The real one writes the URL scheme into the Windows registry or xdg-mime on init.
class FakeDeepLinks extends Fake implements DeepLinkService {
  @override
  Future<void> init() async {}

  @override
  void dispose() {}
}

class FakeSnapshots extends Fake implements SnapshotService {
  final List<LibraryEntry> entries;

  FakeSnapshots(this.entries);

  @override
  Future<List<LibraryEntry>> fetchSnapshot({
    required String sortBy,
    int page = 1,
    int limit = 10,
  }) async {
    final start = (page - 1) * limit;
    if (start >= entries.length) return const [];
    return entries.sublist(start, (start + limit).clamp(0, entries.length));
  }
}
