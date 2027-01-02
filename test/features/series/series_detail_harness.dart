import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/series/models/related_series.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:drift/native.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/series_link.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/series/models/series_cover.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/lists/services/library_lists_service.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';

import '../../support/fake_reminders.dart';
import '../lists/lists_fakes.dart';

class NoStacks extends Fake implements StackService {}

class MockSeriesService extends Fake implements SeriesService {
  Series? seriesResponse;
  Object? error;
  bool fetchSeriesCalled = false;
  bool fetchCoversCalled = false;
  Object? coversError;
  int coverCalls = 0;
  bool delayFetch = false;

  int refreshCalls = 0;

  @override
  Future<List<SeriesLink>> fetchSeriesLinks(String id) async => [];

  @override
  Future<Series> refreshSeries(String id) {
    refreshCalls++;
    return fetchSeries(id);
  }

  @override
  void prefetchSeries(String id) {}

  @override
  Future<Series> fetchSeries(String id) async {
    fetchSeriesCalled = true;
    if (delayFetch) await Future.delayed(const Duration(milliseconds: 100));
    if (error != null) throw error!;
    return seriesResponse ??
        Series.fromJson({
          'id': id,
          'title': 'Fetched Title',
          'description': 'Fetched Description',
        });
  }

  @override
  get logger => LoggingService.logger;

  @override
  Future<List<SeriesCover>> fetchSeriesCovers(String id) async {
    fetchCoversCalled = true;
    coverCalls++;
    if (coversError != null) throw coversError!;
    return [];
  }

  @override
  Future<List<RelatedSeries>> fetchSeriesRelated(String id) async => [];
  @override
  Future<List<News>> fetchSeriesNews(String id) async => [];
  @override
  Future<List<SeriesCollection>> fetchSeriesCollections(String id) async => [];
  @override
  Future<List<SeriesWork>> fetchSeriesWorks(String id) async => [];
}

class MockLibraryService extends Fake implements LibraryService {
  final _controller = StreamController<LibraryEntry?>.broadcast(sync: true);
  LibraryEntry? currentEntry;
  bool createCalled = false;
  bool deleteCalled = false;

  @override
  Stream<LibraryEntry?> watchEntryFromDb(String id) {
    return Stream.multi((controller) {
      controller.add(currentEntry);
      final sub = _controller.stream.listen(controller.add);
      controller.onCancel = () => sub.cancel();
    }, isBroadcast: true);
  }

  @override
  Future<void> createLibraryEntry(String id, String status) async {
    createCalled = true;
    currentEntry = LibraryEntry(
      id: id,
      state: status,
      series: Series.fromJson({'id': id, 'title': 'Test Manga'}),
    );
    _controller.add(currentEntry);
  }

  Object? stateError;
  String? lastState;

  @override
  Future<void> updateLibraryEntryState(
    String seriesId,
    String state, {
    int? totalChapters,
    int? totalVolumes,
    bool? completeChapters,
    bool? completeVolumes,
  }) async {
    if (stateError != null) throw stateError!;
    lastState = state;
  }

  @override
  Future<void> deleteEntry(String id) async {
    deleteCalled = true;
    currentEntry = null;
    _controller.add(null);
  }
}

class MockProfileAuthService extends ChangeNotifier
    implements ProfileAuthService {
  bool _isLoggedIn = false;
  @override
  final ValueNotifier<bool> awaitingBrowser = ValueNotifier(false);
  @override
  void cancelLogin() {}
  @override
  Future<void> reopenBrowser() async {}
  @override
  bool get isLoggedIn => _isLoggedIn;
  set isLoggedIn(bool value) {
    _isLoggedIn = value;
    notifyListeners();
  }

  @override
  MbProfile? get cachedProfile => null;
  @override
  bool get hasStackScopes => _isLoggedIn;
  @override
  bool hasScopes(Iterable<String> required) => _isLoggedIn;
  @override
  List<String> get refreshScopes => const [];

  @override
  Future<void> init() async {}
  @override
  Future<bool> restoreSession() async => true;
  @override
  Future<void> retire() async {}
  @override
  Future<void> login() async {}
  @override
  Future<void> logout() async {}
  @override
  final Object session = Object();
  @override
  Future<void> ensureLibraryOwner() async {}
  @override
  Future<String?> libraryOwnerId() async => null;
  @override
  Future<bool> hasSession() async => _isLoggedIn;
  @override
  Future<MbProfile> fetchProfile({bool forceRefresh = false}) async =>
      MbProfile(id: '1', role: 'user', scopes: []);
  @override
  Future<String> getValidAccessToken() async => 'token';
  @override
  Future<http.Response> sendAuthorized(
    Future<http.Response> Function(String token) send,
  ) => send('token');
}

class SeriesDetailFakes {
  final series = MockSeriesService();
  final library = MockLibraryService();
  final auth = MockProfileAuthService();
  final db = AppDatabase.forTesting(NativeDatabase.memory());
}

Future<SeriesDetailFakes> registerSeriesDetailFakes() async {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall methodCall) async => '.',
      );
  SharedPreferences.setMockInitialValues({});
  await resetServiceLocator();
  await SettingsManager().init();

  final fakes = SeriesDetailFakes();
  getIt.registerSingleton<LoggingService>(LoggingService());
  getIt.registerSingleton<AppDatabase>(fakes.db);
  getIt.registerSingleton<SeriesService>(fakes.series);
  getIt.registerSingleton<LibraryService>(fakes.library);
  getIt.registerSingleton<ProfileAuthService>(fakes.auth);
  getIt.registerSingleton<MetadataService>(MetadataService());
  getIt.registerSingleton<SeriesSearchService>(SeriesSearchService());
  final stacks = NoStacks();
  getIt.registerSingleton<StackService>(stacks);
  getIt.registerSingleton<LibraryListsService>(FakeListsService());
  getIt.registerSingleton<ReleaseReminderService>(
    fakeReminders(auth: fakes.auth),
  );
  getIt.registerSingleton<StackStatusController>(
    StackStatusController(service: stacks, auth: fakes.auth),
  );
  return fakes;
}
