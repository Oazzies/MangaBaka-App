import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/core/widgets/design/mb_refresh_indicator.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/home/controllers/home_feed_controller.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/home_stacks_rail.dart';
import 'package:mangabaka_app/features/home/widgets/home_publishers_rail.dart';
import 'package:mangabaka_app/features/home/widgets/home_rail.dart';
import 'package:mangabaka_app/features/home/widgets/home_upcoming_rail.dart';
import 'package:mangabaka_app/features/home/widgets/home_trending_section.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';
import 'package:mangabaka_app/features/navigation/widgets/settings_app_bar_button.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

/// Mirrors the sections of the web `/discover` page.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static final _logger = LoggingService.logger;

  late final HomeFeedController _feed;

  @override
  void initState() {
    super.initState();
    _feed = HomeFeedController(
      auth: getIt<ProfileAuthService>(),
      publisherSearch: getIt<PublisherSearchService>(),
    )..start();
    _logger.info('HomeScreen initialized');
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  void _openTrendingAll() {
    final l10n = LocalizationService();
    Navigator.of(context).push(
      AppTransitions.slideRight(
        BrowseResultsScreen(
          sortType: l10n.translate('trending'),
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

        return Scaffold(
          backgroundColor: context.colors.background,
          appBar: mbScreenAppBar(
            title: l10n.translate('home'),
            isRoot: true,
            actions: [
              const SettingsAppBarButton(),
              const SizedBox(width: 4),
            ],
          ),
          body: MbRefreshIndicator(
            color: context.colors.accent,
            backgroundColor: context.colors.surface,
            onRefresh: feed.refresh,
            child: WidgetUtils.responsiveConstraint(
              ListView(
                padding: const EdgeInsets.only(top: 8, bottom: 24),
                children: [
                  HomeTrendingSection(
                    series: feed.trending,
                    loading: feed.loadingTrending,
                    selectedType: feed.trendingType,
                    window: feed.trendingWindowDays,
                    onTypeChanged: feed.setTrendingType,
                    onWindowChanged: feed.setTrendingWindow,
                    onViewAll: _openTrendingAll,
                  ),
                  HomeUpcomingRail(data: feed.upcoming),
                  if (feed.showForYou || feed.loadingRails)
                    HomeRail(
                      title: l10n.translate('for_you'),
                      series: feed.forYou,
                      loading: feed.loadingRails && feed.showForYou,
                    ),
                  for (final rail in feed.genreRails)
                    HomeRail(
                      title: l10n
                          .translate('top_in_genre')
                          .replaceAll('{genre}', rail.genre.name),
                      series: rail.series,
                      onViewAll: () => _openGenreAll(rail.genre),
                    ),
                  HomePublishersRail(publishers: feed.publishers),
                  HomeStacksRail(
                    service: getIt<StackService>(),
                    status: getIt<StackStatusController>(),
                  ),
                  HomeRail(
                    title: l10n.translate('rising'),
                    series: feed.rising,
                    loading: feed.loadingRails,
                  ),
                  HomeRail(
                    title: l10n.translate('hidden_gems'),
                    series: feed.hiddenGems,
                    loading: feed.loadingRails,
                  ),
                  HomeRail(
                    title: l10n.translate('new_releases'),
                    series: feed.newReleases,
                    loading: feed.loadingRails,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
