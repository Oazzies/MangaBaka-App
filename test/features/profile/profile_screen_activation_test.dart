import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/screens/profile_screen.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/snapshot_service.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_backend.dart';
import '../../support/fake_service_locator.dart';
import '../../support/fake_services.dart';
import '../../support/fixtures.dart';
import '../../support/test_app.dart';

class _CountingAuth extends FakeAuth {
  _CountingAuth() : super(signedIn: true);

  int profileFetches = 0;
  bool profileHere = true;

  @override
  MbProfile? get cachedProfile => profileHere ? super.cachedProfile : null;

  void profileArrives() {
    profileHere = true;
    notifyListeners();
  }

  @override
  Future<MbProfile> fetchProfile({bool forceRefresh = false}) {
    profileFetches++;
    return super.fetchProfile(forceRefresh: forceRefresh);
  }
}

class _CountingSnapshots extends FakeSnapshots {
  _CountingSnapshots() : super(Fixtures.library(5));

  int fetches = 0;

  @override
  Future<List<LibraryEntry>> fetchSnapshot({
    required String sortBy,
    int page = 1,
    int limit = 10,
  }) {
    fetches++;
    return super.fetchSnapshot(sortBy: sortBy, page: page, limit: limit);
  }
}

void main() {
  late _CountingAuth auth;
  late _CountingSnapshots snapshots;
  late FakeBackend backend;
  final tab = ValueNotifier<int>(0);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    LocalizationService.resetForTesting();
    HttpOverrides.global = backend = FakeBackend(populated: true);
    await resetServiceLocator();
    registerFakeServices(signedIn: true, library: Fixtures.library(5));
    auth = _CountingAuth();
    snapshots = _CountingSnapshots();
    getIt
      ..unregister<ProfileAuthService>()
      ..registerSingleton<ProfileAuthService>(auth)
      ..unregister<SnapshotService>()
      ..registerSingleton<SnapshotService>(snapshots);
    tab.value = 0;
  });

  tearDown(tearDownEnvironment);

  int headerFetches() =>
      backend.requests.where((u) => u.path == '/v2/my/profile').length;

  Future<void> pumpTabs(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<int>(
          valueListenable: tab,
          builder: (_, index, _) => IndexedStack(
            index: index,
            children: const [SizedBox.expand(), ProfileScreen()],
          ),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('loads nothing while hidden in the tab stack', (tester) async {
    await pumpTabs(tester);

    expect(auth.profileFetches, 0);
    expect(snapshots.fetches, 0);
    expect(headerFetches(), 0);

    tab.value = 1;
    await settle(tester);

    expect(auth.profileFetches, 1);
    expect(snapshots.fetches, 2);
    expect(headerFetches(), 1);

    tab.value = 0;
    await settle(tester);
    tab.value = 1;
    await settle(tester);

    expect(auth.profileFetches, 1);
    expect(snapshots.fetches, 2);
    await disposeApp(tester);
  });

  testWidgets('a profile that arrived before the tab opened is shown', (
    tester,
  ) async {
    auth.profileHere = false;
    await pumpTabs(tester);
    auth.profileArrives();
    await settle(tester);

    tab.value = 1;
    await settle(tester);

    expect(find.byType(ProfileHeader), findsOneWidget);
    await disposeApp(tester);
  });
}
