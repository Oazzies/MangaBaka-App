import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_header_controller.dart';
import 'package:mangabaka_app/features/profile/mixins/profile_data_mixin.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/models/profile_badge.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/snapshot_service.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';

import '../../support/fixtures.dart';

MbProfile _profile() =>
    MbProfile(id: 'u1', role: 'user', scopes: [], preferredUsername: 'tester');

class _FakeAuth extends Fake implements ProfileAuthService {
  @override
  bool get isLoggedIn => false;

  @override
  Future<MbProfile> fetchProfile({bool forceRefresh = false}) async =>
      _profile();
}

class _FakeProfileApi extends Fake implements ProfileApi {
  @override
  Future<ProfileDetails> fetchMine() async => ProfileDetails.empty;

  @override
  Future<List<ProfileBadge>> resolveBadges(List<EarnedBadge> earned) async =>
      const [];

  @override
  ProfileDetails? cachedMine(String owner) => null;

  @override
  List<ProfileBadge>? cachedBadges(List<EarnedBadge> earned) => null;
}

class _FakeStats extends Fake implements StatisticsService {
  bool fail = false;

  @override
  Future<LibraryStatistics> getStatistics({
    List<String>? contentPreferences,
    bool highlights = true,
  }) async {
    if (fail) throw DatabaseException(message: 'boom');
    return (
      totals: (
        totalSeries: 10,
        chaptersRead: 500,
        volumesRead: 30,
        totalRereads: 2,
        meanScore: 78.5,
        completionRate: 40.0,
        finishRate: 80.0,
      ),
      highestRated: null,
      mostReread: null,
      topPublishers: const <NameCount>[],
      topGenres: const <NameCount>[],
      scoreSpread: const <int>[],
    );
  }
}

/// Serves full pages until [lastPage], and lets a test hold a page open.
class _PagedSnapshots extends Fake implements SnapshotService {
  final int lastPage;
  final List<int> requested = [];
  Completer<void>? hold;

  _PagedSnapshots({this.lastPage = 3});

  @override
  Future<List<LibraryEntry>> fetchSnapshot({
    required String sortBy,
    int page = 1,
    int limit = 10,
  }) async {
    requested.add(page);
    final gate = hold;
    if (gate != null) await gate.future;
    if (page > lastPage) return const [];
    return [Fixtures.libraryEntry(page)];
  }
}

class _TestWidget extends StatefulWidget {
  final StatisticsService stats;
  final SnapshotService snapshot;
  final LibraryService library;

  const _TestWidget({
    required this.stats,
    required this.snapshot,
    required this.library,
  });

  @override
  State<_TestWidget> createState() => _TestWidgetState();
}

class _TestWidgetState extends State<_TestWidget>
    with ProfileDataMixin<_TestWidget> {
  @override
  ProfileAuthService get auth => _FakeAuth();

  @override
  LibraryService get libraryService => widget.library;

  @override
  StatisticsService get statisticsService => widget.stats;

  @override
  SnapshotService get snapshotService => widget.snapshot;

  @override
  final ProfileHeaderController header = ProfileHeaderController(
    api: _FakeProfileApi(),
  );

  @override
  void dispose() {
    header.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container();
}

void main() {
  late AppDatabase db;
  late LibraryService libraryService;

  setUpAll(() async => LoggingService.setup());

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    db = AppDatabase.forTesting(NativeDatabase.memory());
    getIt.registerSingleton<AppDatabase>(db);
    libraryService = LibraryService(auth: _FakeAuth(), database: db);
  });

  tearDown(() async {
    await db.close();
    await resetServiceLocator();
  });

  Future<_TestWidgetState> pumpState(
    WidgetTester tester, {
    StatisticsService? stats,
    SnapshotService? snapshot,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: _TestWidget(
          stats: stats ?? _FakeStats(),
          snapshot: snapshot ?? _PagedSnapshots(),
          library: libraryService,
        ),
      ),
    );
    return tester.state<_TestWidgetState>(find.byType(_TestWidget));
  }

  group('fetchStatistics', () {
    testWidgets('fills the totals', (tester) async {
      final state = await pumpState(tester);

      await state.fetchStatistics();
      await tester.pump();

      expect(state.totals.totalSeries, 10);
      expect(state.totals.chaptersRead, 500);
      expect(state.totals.volumesRead, 30);
      expect(state.totals.meanScore, 78.5);
    });

    testWidgets('a database failure keeps the screen usable', (tester) async {
      final stats = _FakeStats()..fail = true;
      final state = await pumpState(tester, stats: stats);

      await state.fetchStatistics();
      await tester.pump();

      expect(state.totals, StatisticsService.emptyTotals);
      expect(tester.takeException(), isNull);
    });
  });

  group('snapshot feeds', () {
    testWidgets('pages forward until a page comes back empty', (tester) async {
      final snapshots = _PagedSnapshots(lastPage: 2);
      final state = await pumpState(tester, snapshot: snapshots);

      for (var i = 0; i < 4; i++) {
        await state.fetchRecentlyAdded();
      }
      await tester.pump();

      expect(snapshots.requested, [1, 2, 3]);
      expect(state.recentlyAdded, hasLength(2));
      expect(state.hasMoreAdded, isFalse);
    });

    testWidgets('an initial load restarts at page one', (tester) async {
      final snapshots = _PagedSnapshots(lastPage: 2);
      final state = await pumpState(tester, snapshot: snapshots);

      for (var i = 0; i < 3; i++) {
        await state.fetchRecentlyChanged();
      }
      snapshots.requested.clear();
      await state.fetchRecentlyChanged(initial: true);
      await tester.pump();

      expect(snapshots.requested, [1]);
      expect(state.recentlyChanged.map((e) => e.id), [
        Fixtures.libraryEntry(1).id,
      ]);
      expect(state.hasMoreChanged, isTrue);
    });

    testWidgets('an initial load discards a page still in flight', (
      tester,
    ) async {
      final snapshots = _PagedSnapshots();
      final state = await pumpState(tester, snapshot: snapshots);
      await state.fetchRecentlyChanged();

      snapshots.hold = Completer();
      final stale = state.fetchRecentlyChanged();
      final fresh = state.fetchRecentlyChanged(initial: true);
      snapshots.hold!.complete();
      await Future.wait([stale, fresh]);
      await tester.pump();

      expect(state.recentlyChanged.map((e) => e.id), [
        Fixtures.libraryEntry(1).id,
      ]);
      expect(state.changedFeed.page, 2);
      expect(state.isLoadingChanged, isFalse);
    });

    testWidgets('clearing for a new account resets the feeds', (tester) async {
      final snapshots = _PagedSnapshots();
      final state = await pumpState(tester, snapshot: snapshots);
      await state.fetchRecentlyAdded();
      await state.fetchRecentlyAdded();
      await state.fetchStatistics();

      state.clearProfileData();
      snapshots.requested.clear();
      await state.fetchRecentlyAdded();

      expect(snapshots.requested, [1]);
      expect(state.totals, StatisticsService.emptyTotals);
    });
  });
}
