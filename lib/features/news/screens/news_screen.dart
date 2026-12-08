import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/news/controllers/news_feed_controller.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/news/widgets/news_feed_views.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/navigation/widgets/settings_app_bar_button.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_refresh_indicator.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';

class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  static final _logger = LoggingService.logger;
  late final NewsFeedController _feed;
  late final SeriesService _seriesService = getIt<SeriesService>();
  final ScrollController _scrollController = ScrollController();
  bool _showBackToTop = false;
  Timer? _refreshFloor;
  Completer<void>? _refreshFloorDone;

  @override
  void initState() {
    super.initState();
    _feed = NewsFeedController(service: getIt<NewsService>())
      ..addListener(_onFeedChanged);
    _feed.start();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _endRefreshFloor();
    _feed
      ..removeListener(_onFeedChanged)
      ..dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onFeedChanged() {
    if (!mounted) return;
    setState(() {});
    // A page that does not fill the screen leaves nothing to scroll for the next one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkPaginationTrigger();
    });
  }

  Future<void> _onRefresh() async {
    _logger.info('User triggered manual refresh for news');
    await Future.wait([_feed.refresh(), _startRefreshFloor()]);
  }

  /// Keeps the indicator up long enough not to flicker. A cancelled floor still
  /// completes, or the refresh awaiting it would never end.
  Future<void> _startRefreshFloor() {
    _endRefreshFloor();
    final done = Completer<void>();
    _refreshFloorDone = done;
    _refreshFloor = Timer(const Duration(milliseconds: 800), done.complete);
    return done.future;
  }

  void _endRefreshFloor() {
    _refreshFloor?.cancel();
    final done = _refreshFloorDone;
    if (done != null && !done.isCompleted) done.complete();
  }

  void _onScroll() {
    _checkPaginationTrigger();
    _checkBackToTopVisibility();
  }

  void _checkPaginationTrigger() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >=
        position.maxScrollExtent - AppConstants.scrollThresholdPx) {
      _feed.loadMore();
    }
  }

  void _checkBackToTopVisibility() {
    final shouldShow = _scrollController.offset > 500;
    if (shouldShow != _showBackToTop) {
      setState(() => _showBackToTop = shouldShow);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([LocalizationService(), SettingsManager()]),
      builder: (context, _) {
        final l10n = LocalizationService();
        final settings = SettingsManager();
        final screenWidth = MediaQuery.of(context).size.width;
        final isLandscape =
            MediaQuery.of(context).orientation == Orientation.landscape;

        final isGrid =
            settings.newsListColumns > 1 && screenWidth > 400 && isLandscape;

        return Scaffold(
          backgroundColor: context.colors.background,
          appBar: _buildAppBar(l10n, settings, screenWidth, isLandscape),
          body: Actions(
            actions: <Type, Action<Intent>>{
              RefreshIntent: CallbackAction<RefreshIntent>(
                onInvoke: (_) {
                  _onRefresh();
                  return null;
                },
              ),
            },
            child: WidgetUtils.responsiveConstraint(
              SafeArea(child: _buildContent(l10n, isGrid)),
              maxWidth: isGrid ? double.infinity : 800,
            ),
          ),
          floatingActionButton: _buildBackToTopFab(l10n),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(
    LocalizationService l10n,
    SettingsManager settings,
    double screenWidth,
    bool isLandscape,
  ) {
    return AppBar(
      centerTitle: true,
      title: Text(
        l10n.translate('news').toUpperCase(),
        style: AppTypography.display(color: context.colors.text, fontSize: 20),
      ),
      actions: [
        if (isLandscape)
          WidgetUtils.tooltip(
            message: l10n.translate('toggle_layout'),
            child: IconButton(
              icon: Icon(
                settings.newsListColumns == 2
                    ? Icons.view_agenda_outlined
                    : Icons.grid_view_rounded,
                color: context.colors.text,
              ),
              onPressed: () {
                settings.setNewsListColumns(
                  settings.newsListColumns == 1 ? 2 : 1,
                );
              },
            ),
          ),
        const SettingsAppBarButton(),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildContent(LocalizationService l10n, bool isGrid) {
    final items = _feed.items;
    if (items.isEmpty && _feed.refreshing) {
      return const Center(child: MbSpinner());
    }
    return MbRefreshIndicator(
      onRefresh: _onRefresh,
      child: items.isEmpty
          ? NewsEmptyState(
              l10n: l10n,
              errorKey: _feed.errorKey,
              onRetry: _feed.refresh,
            )
          : NewsFeed(
              scrollController: _scrollController,
              newsList: items,
              columns: isGrid ? 2 : 1,
              loadingMore: _feed.loadingMore,
              loadMoreFailed: _feed.loadMoreFailed,
              onRetryLoadMore: _feed.retryLoadMore,
              prefetch: _seriesService.prefetchSeries,
            ),
    );
  }

  Widget? _buildBackToTopFab(LocalizationService l10n) {
    if (!_showBackToTop) return null;
    return NewsBackToTopFab(
      l10n: l10n,
      scrollController: _scrollController,
    );
  }
}
