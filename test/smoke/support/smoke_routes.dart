import 'package:flutter/material.dart';
import 'package:mangabaka_app/desktop/screens/browse/desktop_browse_screen.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_home_screen.dart';
import 'package:mangabaka_app/desktop/screens/library/desktop_library_screen.dart';
import 'package:mangabaka_app/desktop/screens/news/desktop_news_screen.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_screen.dart';
import 'package:mangabaka_app/desktop/screens/settings/desktop_settings_screen.dart';
import 'package:mangabaka_app/features/activity/screens/activity_screen.dart';
import 'package:mangabaka_app/features/activity/screens/series_history_screen.dart';
import 'package:mangabaka_app/features/profile/screens/profile_editor_screen.dart';
import 'package:mangabaka_app/features/profile/screens/public_profile_screen.dart';
import 'package:mangabaka_app/features/browse/screens/browse_publishers_screen.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/browse/screens/browse_screen.dart';
import 'package:mangabaka_app/features/browse/screens/mix_screen.dart';
import 'package:mangabaka_app/features/collections/screens/collection_detail_screen.dart';
import 'package:mangabaka_app/features/collections/screens/collections_browse_screen.dart';
import 'package:mangabaka_app/features/collections/screens/edition_detail_screen.dart';
import 'package:mangabaka_app/features/collections/screens/work_detail_screen.dart';
import 'package:mangabaka_app/features/home/screens/discovery_queue_screen.dart';
import 'package:mangabaka_app/features/home/screens/home_customize_screen.dart';
import 'package:mangabaka_app/features/home/screens/home_screen.dart';
import 'package:mangabaka_app/features/home/screens/upcoming_works_screen.dart';
import 'package:mangabaka_app/features/library/screens/library_screen.dart';
import 'package:mangabaka_app/features/lists/screens/library_list_screen.dart';
import 'package:mangabaka_app/features/lists/screens/library_lists_screen.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/navigation/screens/onboarding_screen.dart';
import 'package:mangabaka_app/features/news/screens/news_screen.dart';
import 'package:mangabaka_app/features/profile/screens/logs_screen.dart';
import 'package:mangabaka_app/features/profile/screens/profile_screen.dart';
import 'package:mangabaka_app/features/profile/screens/settings_category_screen.dart';
import 'package:mangabaka_app/features/profile/screens/settings_screen.dart';
import 'package:mangabaka_app/features/profile/screens/statistics_screen.dart';
import 'package:mangabaka_app/features/profile/screens/translation_credits_screen.dart';
import 'package:mangabaka_app/features/profile/screens/year_in_review_screen.dart';
import 'package:mangabaka_app/features/publisher/screens/publisher_detail_screen.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/screens/full_screen_image_screen.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series_review/screens/series_review_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/my_stacks_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_detail_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_editor_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_hub_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_list_screen.dart';
import 'package:mangabaka_app/features/transfer/screens/resolve_conflicts_screen.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_screen.dart';

import '../../features/series_review/support/fake_series_review.dart';
import '../../features/transfer/support/sample_review.dart';
import '../../support/fixtures.dart';
import '../../support/work_fixtures.dart';
import 'form_factors.dart';
import 'smoke_hosts.dart';

/// A shell destination ([tab]) or a route pushed over the shell ([build]).
class SmokeRoute {
  final String name;

  /// What must be on screen once the route has settled.
  final Type screen;
  final int? tab;
  final Widget Function()? build;
  final Set<SmokeLayout> layouts;

  const SmokeRoute.tab(
    this.name,
    this.screen,
    int this.tab, {
    this.layouts = const {SmokeLayout.mobile},
  }) : build = null;

  const SmokeRoute.push(
    this.name,
    this.screen,
    Widget Function() this.build, {
    this.layouts = const {SmokeLayout.mobile, SmokeLayout.desktop},
  }) : tab = null;
}

/// The app's root: phone and tablet chrome, or the desktop shell at desktop sizes.
Widget smokeShell() => MainScreen();

const _desktop = {SmokeLayout.desktop};
const _mobile = {SmokeLayout.mobile};

final smokeRoutes = <SmokeRoute>[
  const SmokeRoute.tab('home', HomeScreen, 0),
  const SmokeRoute.tab('library', LibraryScreen, 1),
  const SmokeRoute.tab('browse', BrowseScreen, 2),
  const SmokeRoute.tab('news', NewsScreen, 3),
  const SmokeRoute.tab('profile', ProfileScreen, 4),
  const SmokeRoute.tab('home', DesktopHomeScreen, 0, layouts: _desktop),
  const SmokeRoute.tab('library', DesktopLibraryScreen, 1, layouts: _desktop),
  const SmokeRoute.tab('browse', DesktopBrowseScreen, 2, layouts: _desktop),
  const SmokeRoute.tab('news', DesktopNewsScreen, 3, layouts: _desktop),
  const SmokeRoute.tab('profile', DesktopProfileScreen, 4, layouts: _desktop),
  const SmokeRoute.tab('settings', DesktopSettingsScreen, 5, layouts: _desktop),
  SmokeRoute.push(
    'series detail',
    SeriesDetailScreen,
    () => SeriesDetailScreen(series: Fixtures.series(2)),
  ),
  SmokeRoute.push(
    'series detail, sparse',
    SeriesDetailScreen,
    () => SeriesDetailScreen(series: Fixtures.series(1)),
  ),
  SmokeRoute.push(
    'cover viewer',
    FullScreenImageScreen,
    () => FullScreenImageScreen(
      imageUrls: [Fixtures.series(2).coverUrl, Fixtures.series(3).coverUrl],
    ),
  ),
  SmokeRoute.push(
    'browse results',
    BrowseResultsScreen,
    () =>
        const BrowseResultsScreen(sortType: 'Trending', sortBy: 'trending_7d'),
  ),
  SmokeRoute.push(
    'browse publishers',
    BrowsePublishersScreen,
    () => const BrowsePublishersScreen(),
  ),
  SmokeRoute.push('mix', MixScreen, () => const MixScreen()),
  SmokeRoute.push(
    'discovery queue',
    DiscoveryQueueScreen,
    () => const DiscoveryQueueScreen(),
  ),
  SmokeRoute.push(
    'customize home',
    HomeCustomizeScreen,
    () => const HomeCustomizeScreen(),
  ),
  SmokeRoute.push(
    'upcoming works',
    UpcomingWorksScreen,
    () => const UpcomingWorksScreen(),
  ),
  SmokeRoute.push(
    'collections',
    CollectionsBrowseScreen,
    () => const CollectionsBrowseScreen(),
  ),
  SmokeRoute.push(
    'collection detail',
    CollectionDetailScreen,
    () => CollectionDetailScreen(collection: smokeCollection),
  ),
  SmokeRoute.push(
    'work detail',
    WorkDetailScreen,
    () => const WorkDetailScreen(workId: WorkFixtures.fullId),
  ),
  SmokeRoute.push(
    'work detail (sparse)',
    WorkDetailScreen,
    () => const WorkDetailScreen(workId: WorkFixtures.sparseId),
  ),
  SmokeRoute.push(
    'edition detail',
    EditionDetailScreen,
    () => const EditionDetailScreen(editionId: WorkFixtures.editionId),
  ),
  SmokeRoute.push(
    'edition detail (opened from a work)',
    EditionDetailScreen,
    () => EditionDetailScreen(
      editionId: WorkFixtures.sparseEditionId,
      partOf: [SeriesCollection.fromJson(WorkFixtures.collectionJson())],
    ),
  ),
  SmokeRoute.push(
    'publisher detail',
    PublisherDetailScreen,
    () => const PublisherDetailScreen(publisherId: '7', name: 'Publisher'),
  ),
  SmokeRoute.push(
    'import and export',
    TransferScreen,
    () => const TransferScreen(),
  ),
  SmokeRoute.push(
    'resolve conflicts',
    ResolveConflictsScreen,
    () => ResolveConflictsScreen(review: sampleReview(), sourceName: 'AniList'),
  ),
  const SmokeRoute.push(
    'series to review',
    SeriesReviewScreen,
    sampleSeriesReview,
  ),
  SmokeRoute.push('lists', LibraryListsScreen, libraryListsScreen),
  SmokeRoute.push('list', LibraryListScreen, () => const LibraryListHost()),
  SmokeRoute.push('stacks hub', StacksHubScreen, () => const StacksHubScreen()),
  SmokeRoute.push('my stacks', MyStacksScreen, () => const MyStacksScreen()),
  SmokeRoute.push(
    'stacks of a series',
    StacksListScreen,
    () => const StacksListScreen(
      source: StacksListSource.series('1002', 'A Long Series Title'),
    ),
  ),
  SmokeRoute.push(
    'stack detail',
    StackDetailScreen,
    () => const StackDetailScreen(stackId: 501),
  ),
  SmokeRoute.push(
    'stack editor',
    StackEditorScreen,
    () => const StackEditorScreen(stackId: 503),
  ),
  SmokeRoute.push('activity', ActivityScreen, () => const ActivityScreen()),
  SmokeRoute.push(
    'activity of a user',
    ActivityScreen,
    () => const ActivityScreen(username: 'Jippi'),
  ),
  SmokeRoute.push(
    'history of a series',
    SeriesHistoryScreen,
    () => const SeriesHistoryScreen(
      seriesId: '1002',
      seriesTitle: 'A Long Series Title',
    ),
  ),
  SmokeRoute.push(
    'public profile',
    PublicProfileScreen,
    () => const PublicProfileScreen(username: 'Jippi'),
  ),
  SmokeRoute.push(
    'your public profile',
    PublicProfileScreen,
    () => const PublicProfileScreen.mine(),
  ),
  SmokeRoute.push(
    'profile editor',
    ProfileEditorScreen,
    () => const ProfileEditorScreen(),
  ),
  SmokeRoute.push(
    'year in review',
    YearInReviewScreen,
    () => const YearInReviewScreen(year: 2026),
  ),
  SmokeRoute.push(
    'statistics',
    StatisticsScreen,
    () => const StatisticsScreen(),
  ),
  SmokeRoute.push(
    'onboarding again',
    OnboardingScreen,
    () => const OnboardingScreen(isRedoing: true),
  ),
  SmokeRoute.push(
    'settings',
    SettingsScreen,
    () => const SettingsScreen(),
    layouts: _mobile,
  ),
  SmokeRoute.push(
    'settings category',
    SettingsCategoryScreen,
    () => const SettingsCategoryScreen(title: 'General', children: []),
    layouts: _mobile,
  ),
  SmokeRoute.push(
    'logs',
    LogsScreen,
    () => const LogsScreen(),
    layouts: _mobile,
  ),
  SmokeRoute.push(
    'translation credits',
    TranslationCreditsScreen,
    () => const TranslationCreditsScreen(),
    layouts: _mobile,
  ),
];

/// Screens the harness cannot open, and why.
const smokeUnreachable = <String, String>{
  'BarcodeScannerScreen':
      'opens the camera through mobile_scanner, which has no test platform',
};
