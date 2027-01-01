@Tags(['responsive'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/activity/screens/activity_screen.dart';
import 'package:mangabaka_app/features/activity/screens/series_history_screen.dart';
import 'package:mangabaka_app/features/profile/screens/profile_editor_screen.dart';
import 'package:mangabaka_app/features/profile/screens/public_profile_screen.dart';
import 'package:mangabaka_app/features/profile/screens/year_in_review_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/my_stacks_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_detail_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_editor_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_hub_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_list_screen.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_home_screen.dart';
import 'package:mangabaka_app/desktop/screens/lists/desktop_lists_page.dart';
import 'package:mangabaka_app/desktop/shell/desktop_shell.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/collections/screens/edition_detail_screen.dart';
import 'package:mangabaka_app/features/collections/screens/work_detail_screen.dart';
import 'package:mangabaka_app/features/home/screens/home_customize_screen.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/lists/controllers/library_lists_controller.dart';
import 'package:mangabaka_app/features/lists/services/library_lists_service.dart';
import 'package:mangabaka_app/features/lists/widgets/library_list_flows.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/transfer/screens/resolve_conflicts_screen.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_screen.dart';

import '../features/series_review/support/fake_series_review.dart';
import '../features/transfer/support/sample_review.dart';
import '../support/fixtures.dart';
import '../support/layout_sweep.dart';
import '../support/test_app.dart';
import '../support/viewports.dart';
import '../support/work_fixtures.dart';

void main() {
  setUpAll(loadAppFonts);

  final routes = <String, Widget Function()>{
    'series detail (full)': () =>
        SeriesDetailScreen(series: Fixtures.series(2)),
    'series detail (sparse)': () =>
        SeriesDetailScreen(series: Fixtures.series(1)),
    'browse results': () =>
        const BrowseResultsScreen(sortType: 'Trending', sortBy: 'trending_7d'),
    'customize home': () => const HomeCustomizeScreen(),
    'import and export': () => const TransferScreen(),
    'resolve conflicts': () =>
        ResolveConflictsScreen(review: sampleReview(), sourceName: 'AniList'),
    'series to review': sampleSeriesReview,
    'stacks hub': () => const StacksHubScreen(),
    'stack detail': () => const StackDetailScreen(stackId: 501),
    'stack detail (owner)': () =>
        const StackDetailScreen(stackId: 502, asOwner: true),
    'stacks of a series': () => const StacksListScreen(
      source: StacksListSource.series('1002', 'A Long Series Title'),
    ),
    'my stacks': () => const MyStacksScreen(),
    'stack editor (new)': () => const StackEditorScreen(),
    'stack editor (edit)': () => const StackEditorScreen(stackId: 503),
    'activity': () => const ActivityScreen(),
    'activity of a user': () => const ActivityScreen(username: 'Jippi'),
    'history of a series': () => const SeriesHistoryScreen(
      seriesId: '1002',
      seriesTitle: 'A Long Series Title',
    ),
    'public profile': () => const PublicProfileScreen(username: 'Jippi'),
    'your public profile': () => const PublicProfileScreen.mine(),
    'profile editor': () => const ProfileEditorScreen(),
    'year in review': () => const YearInReviewScreen(year: 2026),
    'lists manager': () => const _ListsPageHost(),
    'work detail': () => const WorkDetailScreen(workId: WorkFixtures.fullId),
    'work detail (sparse)': () =>
        const WorkDetailScreen(workId: WorkFixtures.sparseId),
    'edition detail': () =>
        const EditionDetailScreen(editionId: WorkFixtures.editionId),
    'edition detail (opened from a work)': () => EditionDetailScreen(
      editionId: WorkFixtures.sparseEditionId,
      partOf: [SeriesCollection.fromJson(WorkFixtures.collectionJson())],
    ),
  };

  for (final env in const [Environment(), Environment(language: 'de')]) {
    group(env.label, () {
      setUp(() => setUpEnvironment(env));
      tearDown(tearDownEnvironment);

      for (final MapEntry(key: name, value: build) in routes.entries) {
        testWidgets(name, (tester) async {
          final log = IssueLog();
          final sizes = WindowSizes.desktop();
          applyViewport(tester, sizes.first);
          addTearDown(() => resetViewport(tester));
          log
            ..viewport = sizes.first
            ..attach(tester);

          await tester.pumpWidget(desktopApp());
          await settle(tester);
          // Pushed from inside the content area, as a tap on a card would.
          final context = tester.element(find.byType(DesktopHomeScreen));
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => build()));
          await settle(tester);

          for (final collapsed in [false, true]) {
            DesktopShell.current!.debugSidebarCollapsed = collapsed;
            await tester.pump(const Duration(seconds: 1));
            await sweep(
              tester,
              log,
              scenario:
                  '$name, sidebar ${collapsed ? 'collapsed' : 'expanded'}',
              viewports: sizes,
            );
          }

          await disposeApp(tester);
          log
            ..detach()
            ..expectClean();
        });
      }
    });
  }
}

/// Owns the controller the library page would otherwise hand the lists page.
class _ListsPageHost extends StatefulWidget {
  const _ListsPageHost();

  @override
  State<_ListsPageHost> createState() => _ListsPageHostState();
}

class _ListsPageHostState extends State<_ListsPageHost> {
  late final LibraryListsController _lists = LibraryListsController(
    service: getIt<LibraryListsService>(),
    library: getIt<LibraryService>(),
  );
  late final LibraryListFlows _flows = LibraryListFlows(_lists);

  @override
  void dispose() {
    _lists.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      DesktopListsPage(lists: _lists, flows: _flows, onOpenList: (_) {});
}
