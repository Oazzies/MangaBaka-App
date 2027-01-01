import 'package:get_it/get_it.dart';
import 'package:mangabaka_app/features/collections/services/collection_service.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/lists/services/library_lists_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/snapshot_service.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';

import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/browse/services/mix_service.dart';
import 'package:mangabaka_app/features/browse/services/book_lookup_service.dart';
import 'package:mangabaka_app/features/updates/services/update_service.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_service.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
// import-direction-ok: the service locator is the composition root, bound for lib/app
import 'package:mangabaka_app/features/source_lookup/services/source_lookup_service.dart';
// import-direction-ok: moves to lib/app with the composition root
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
// import-direction-ok: the composition root, moving to lib/app (ARCHITECTURE.md)
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
// import-direction-ok: moves to lib/app with the composition root
import 'package:mangabaka_app/features/home/services/home_service.dart';
// import-direction-ok: moves to lib/app with the composition root
import 'package:mangabaka_app/features/reminders/services/release_feed.dart';
// import-direction-ok: moves to lib/app with the composition root
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';
// import-direction-ok: moves to lib/app with the composition root
import 'package:mangabaka_app/features/reminders/services/reminder_library.dart';
// import-direction-ok: moves to lib/app with the composition root
import 'package:mangabaka_app/features/reminders/services/reminder_notifications.dart';
// import-direction-ok: moves to lib/app with the composition root
import 'package:mangabaka_app/features/home_widget/services/home_widget_service.dart';
// import-direction-ok: the composition root, moving to lib/app (ARCHITECTURE.md)
import 'package:mangabaka_app/features/profile/services/reading_history_service.dart';
// import-direction-ok: the composition root, moving to lib/app (ARCHITECTURE.md)
import 'package:mangabaka_app/features/profile/services/year_in_review_service.dart';

final getIt = GetIt.instance;

void setupServiceLocator() {
  getIt.registerSingleton<LoggingService>(LoggingService());

  getIt.registerSingleton<BackendHealthService>(
    BackendHealthService(),
    dispose: (service) => service.dispose(),
  );

  getIt.registerSingleton<AppDatabase>(AppDatabase());

  getIt.registerSingleton<ProfileAuthService>(
    ProfileAuthService(unsentEdits: getIt<AppDatabase>().unsentEditsDao),
  );

  getIt.registerSingleton<MetadataService>(MetadataService());

  getIt.registerSingleton<SnapshotService>(
    SnapshotService(auth: getIt<ProfileAuthService>()),
  );

  getIt.registerLazySingleton<StatisticsService>(
    () => StatisticsService(getIt<AppDatabase>()),
  );

  getIt.registerLazySingleton<SeriesService>(() => SeriesService());
  getIt.registerLazySingleton<SeriesSearchService>(() => SeriesSearchService());

  getIt.registerSingleton<LibraryService>(
    LibraryService(
      auth: getIt<ProfileAuthService>(),
      health: getIt<BackendHealthService>(),
    ),
    dispose: (service) => service.waitingEdits.dispose(),
  );
  getIt.registerLazySingleton<LibraryListsService>(
    () => LibraryListsService(database: getIt<AppDatabase>()),
  );

  getIt.registerLazySingleton<NewsService>(() => NewsService());
  getIt.registerLazySingleton<PublisherSearchService>(
    () => PublisherSearchService(),
  );
  getIt.registerLazySingleton<CollectionService>(() => CollectionService());
  getIt.registerLazySingleton<MixService>(() => MixService());
  getIt.registerLazySingleton<BookLookupService>(() => BookLookupService());
  getIt.registerLazySingleton<SourceLookupService>(
    () => SourceLookupService(),
    dispose: (service) => service.dispose(),
  );
  getIt.registerLazySingleton<StackService>(() => StackService());
  getIt.registerLazySingleton<ProfileApi>(
    () => ProfileApi(auth: getIt<ProfileAuthService>()),
  );
  getIt.registerLazySingleton<StackStatusController>(
    () => StackStatusController(),
    dispose: (c) => c.dispose(),
  );
  getIt.registerLazySingleton<ReadingHistoryService>(
    () => ReadingHistoryService(
      activity: getIt<ActivityService>(),
      auth: getIt<ProfileAuthService>(),
    ),
    dispose: (s) => s.dispose(),
  );
  getIt.registerLazySingleton<YearInReviewService>(
    () => YearInReviewService(
      history: getIt<ReadingHistoryService>(),
      database: getIt<AppDatabase>(),
      auth: getIt<ProfileAuthService>(),
    ),
  );
  getIt.registerLazySingleton<ActivityService>(
    () => ActivityService(auth: getIt<ProfileAuthService>()),
    dispose: (s) => s.dispose(),
  );

  getIt.registerLazySingleton<UpdateService>(() => UpdateService());

  getIt.registerSingleton<DeepLinkService>(
    DeepLinkService(sourceLookup: getIt<SourceLookupService>()),
    dispose: (service) => service.dispose(),
  );

  getIt.registerLazySingleton<ReleaseReminderService>(
    () => ReleaseReminderService(
      notifications: SystemReminderNotifications(),
      feed: ReleaseFeed(home: HomeService()),
      library: ReminderLibrary(getIt<AppDatabase>()),
      auth: getIt<ProfileAuthService>(),
    ),
    dispose: (service) => service.dispose(),
  );

  getIt.registerLazySingleton<HomeWidgetService>(
    () => HomeWidgetService(
      library: getIt<LibraryService>(),
      auth: getIt<ProfileAuthService>(),
    ),
    dispose: (service) => service.dispose(),
  );
}

Future<void> resetServiceLocator() async {
  await getIt.reset();
}
