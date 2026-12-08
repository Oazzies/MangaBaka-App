import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_home_widgets.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_trending_board.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_upcoming_rail.dart';
import 'package:mangabaka_app/desktop/shell/desktop_shell.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/home/controllers/home_feed_controller.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/home_stacks_rail.dart';
import 'package:mangabaka_app/features/home/widgets/home_publishers_rail.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_cover_queue.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

part 'desktop_home_rails_part.dart';

class DesktopHomeScreen extends StatefulWidget {
  static final GlobalKey<DesktopHomeScreenState> stateKey =
      GlobalKey<DesktopHomeScreenState>();

  const DesktopHomeScreen({super.key});

  @override
  State<DesktopHomeScreen> createState() => DesktopHomeScreenState();
}

class DesktopHomeScreenState extends State<DesktopHomeScreen>
    implements DesktopRefreshable {
  late final HomeFeedController _feed;
  late final SeriesCoverQueue _upcomingCovers = SeriesCoverQueue(
    fetch: getIt<SeriesService>().fetchSeriesBatch,
  );
  final ValueNotifier<DesktopUpcomingView> _upcomingView = ValueNotifier(
    const DesktopUpcomingView(),
  );

  /// Only used when the window is too narrow to dock the rail beside the feed.
  bool _upcomingOpen = false;

  /// Built the first time it opens, so a closed sidebar costs no widgets.
  bool _upcomingBuilt = false;

  @override
  void initState() {
    super.initState();
    _feed = HomeFeedController(
      auth: getIt<ProfileAuthService>(),
      publisherSearch: getIt<PublisherSearchService>(),
    )..start();
  }

  @override
  void dispose() {
    _feed.dispose();
    _upcomingCovers.dispose();
    _upcomingView.dispose();
    super.dispose();
  }

  @override
  Future<void> refresh() => _feed.refresh();

  void _openTrendingAll() {
    Navigator.of(context).push(
      AppTransitions.slideRight(
        BrowseResultsScreen(
          sortType: LocalizationService().translate('trending'),
          sortBy: _feed.trendingWindowDays == 30
              ? 'trending_30d'
              : 'trending_7d',
          type: _feed.trendingType,
        ),
      ),
    );
  }

  void _openGenreAll(TopGenre genre) {
    Navigator.of(context).push(
      AppTransitions.slideRight(
        BrowseResultsScreen(
          sortType: LocalizationService()
              .translate('top_in_genre')
              .replaceAll('{genre}', genre.name),
          sortBy: 'score_desc',
          tagId: genre.tagId.toString(),
        ),
      ),
    );
  }

  static const double _railMinWidth = 1100;
  static const double _railWidth = 320;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        LocalizationService(),
        SettingsManager(),
        _feed,
      ]),
      builder: (context, _) {
        final l10n = LocalizationService();
        final feed = _feed;

        return DerivedLayoutBuilder<bool>(
          derive: (constraints) => constraints.maxWidth >= _railMinWidth,
          // The feed keeps one tree position either side of the breakpoint, so
          // crossing it never rebuilds the rails or loses the scroll offset.
          builder: (context, showRail) => Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DesktopPageHeader(
                      title: l10n.translate('home'),
                      // With the rail shown, the window controls float over it, not over this header.
                      reserveWindowControls: !showRail,
                      actions: [
                        if (!showRail)
                          DesktopIconButton(
                            icon: Icons.event_note_rounded,
                            filled: _upcomingOpen,
                            tooltip: l10n.translate('upcoming_releases'),
                            onPressed: () => setState(() {
                              _upcomingOpen = !_upcomingOpen;
                              _upcomingBuilt = true;
                            }),
                          ),
                        DesktopIconButton(
                          icon: Icons.refresh_rounded,
                          filled: true,
                          tooltip: '${l10n.translate('refresh')}  (Ctrl+R)',
                          onPressed: refresh,
                        ),
                      ],
                    ),
                    Expanded(
                      child: _withUpcomingOverlay(
                        _feedList(l10n, feed),
                        showRail: showRail,
                      ),
                    ),
                  ],
                ),
              ),
              if (showRail)
                Container(
                  width: _railWidth,
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(color: context.colors.border),
                    ),
                  ),
                  child: _upcomingRail(),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _feedList(LocalizationService l10n, HomeFeedController feed) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 48),
      children: [
        _padded(
          DesktopTrendingBoard(
            series: feed.trending,
            loading: feed.loadingTrending,
            selectedType: feed.trendingType,
            window: feed.trendingWindowDays,
            onTypeChanged: feed.setTrendingType,
            onWindowChanged: feed.setTrendingWindow,
            onViewAll: _openTrendingAll,
            metadata: getIt<MetadataService>(),
          ),
        ),
        if (feed.showForYou || feed.loadingRails)
          _rail(
            l10n.translate('for_you'),
            feed.forYou,
            loading: feed.loadingRails && feed.showForYou,
          ),
        for (final rail in feed.genreRails)
          _rail(
            l10n
                .translate('top_in_genre')
                .replaceAll('{genre}', rail.genre.name),
            rail.series,
            onViewAll: () => _openGenreAll(rail.genre),
          ),
        _padded(_publishersRail()),
        _padded(_stacksRail()),
        _rail(l10n.translate('rising'), feed.rising),
        _rail(l10n.translate('hidden_gems'), feed.hiddenGems),
        _rail(l10n.translate('new_releases'), feed.newReleases),
      ],
    );
  }
}
