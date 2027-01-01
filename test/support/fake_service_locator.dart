import 'package:drift/native.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/browse/services/book_lookup_service.dart';
import 'package:mangabaka_app/features/browse/services/mix_service.dart';
import 'package:mangabaka_app/features/collections/services/collection_service.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_service.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/lists/services/library_lists_service.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/snapshot_service.dart';
import 'package:mangabaka_app/features/profile/services/reading_history_service.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';
import 'package:mangabaka_app/features/profile/services/year_in_review_service.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_lookup_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/updates/services/update_service.dart';

import 'fake_reminders.dart';
import 'fake_services.dart';

/// What `setupServiceLocator` registers, with fakes for auth, library, snapshots and deep links.
void registerFakeServices({
  required bool signedIn,
  required List<LibraryEntry> library,
}) {
  getIt
    ..registerSingleton<LoggingService>(LoggingService())
    ..registerSingleton<BackendHealthService>(
      BackendHealthService(),
      dispose: (s) => s.dispose(),
    )
    ..registerSingleton<AppDatabase>(
      AppDatabase.forTesting(NativeDatabase.memory()),
      dispose: (db) => db.close(),
    )
    ..registerSingleton<ProfileAuthService>(FakeAuth(signedIn: signedIn))
    ..registerSingleton<MetadataService>(MetadataService())
    ..registerSingleton<SnapshotService>(FakeSnapshots(library))
    ..registerLazySingleton<StatisticsService>(
      () => StatisticsService(getIt<AppDatabase>()),
    )
    ..registerLazySingleton<SeriesService>(SeriesService.new)
    ..registerLazySingleton<SeriesSearchService>(SeriesSearchService.new)
    ..registerSingleton<LibraryService>(FakeLibrary(library))
    ..registerLazySingleton<NewsService>(NewsService.new)
    ..registerLazySingleton<PublisherSearchService>(PublisherSearchService.new)
    ..registerLazySingleton<CollectionService>(CollectionService.new)
    ..registerLazySingleton<MixService>(MixService.new)
    ..registerLazySingleton<BookLookupService>(BookLookupService.new)
    ..registerLazySingleton<SourceLookupService>(SourceLookupService.new)
    ..registerLazySingleton<UpdateService>(UpdateService.new)
    ..registerLazySingleton<StackService>(StackService.new)
    ..registerLazySingleton<ProfileApi>(
      () => ProfileApi(auth: getIt<ProfileAuthService>()),
    )
    ..registerLazySingleton<StackStatusController>(
      StackStatusController.new,
      dispose: (c) => c.dispose(),
    )
    ..registerLazySingleton<ActivityService>(
      () => ActivityService(auth: getIt<ProfileAuthService>()),
    )
    ..registerLazySingleton<ReadingHistoryService>(
      () => ReadingHistoryService(
        activity: getIt<ActivityService>(),
        auth: getIt<ProfileAuthService>(),
      ),
      dispose: (s) => s.dispose(),
    )
    ..registerLazySingleton<YearInReviewService>(
      () => YearInReviewService(
        history: getIt<ReadingHistoryService>(),
        database: getIt<AppDatabase>(),
        auth: getIt<ProfileAuthService>(),
      ),
    )
    ..registerLazySingleton<LibraryListsService>(
      () => LibraryListsService(database: getIt<AppDatabase>()),
    )
    ..registerSingleton<DeepLinkService>(FakeDeepLinks())
    ..registerLazySingleton<ReleaseReminderService>(
      () => fakeReminders(auth: getIt<ProfileAuthService>()),
      dispose: (s) => s.dispose(),
    );
}
