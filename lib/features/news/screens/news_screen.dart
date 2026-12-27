import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/navigation/external_links.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/core/widgets/design/mb_refresh_indicator.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/navigation/widgets/settings_app_bar_button.dart';
import 'package:mangabaka_app/features/news/controllers/news_feed_controller.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/news/widgets/news_feed_view.dart';
import 'package:mangabaka_app/features/news/widgets/news_filter_bar.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';

class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  static final _logger = LoggingService.logger;
  late final NewsFeedController _feed;
  final ScrollController _scrollController = ScrollController();
  (NewsKind?, bool) _shown = (null, false);
  bool _showBackToTop = false;
  Timer? _refreshFloor;
  Completer<void>? _refreshFloorDone;

  @override
  void initState() {
    super.initState();
    _feed = NewsFeedController(
      service: getIt<NewsService>(),
      library: getIt<LibraryService>(),
    )..addListener(_onFeedChanged);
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
    final shown = (_feed.kind, _feed.onlyLibrary);
    if (shown != _shown) {
      _shown = shown;
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
    }
    // A page that does not fill the screen leaves nothing to scroll for the next one, and
    // placeholders fill it with nothing to scroll to.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (_feed.pending || _isNearEnd)) _feed.fill();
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
    if (_isNearEnd) _feed.loadMore();
    _checkBackToTopVisibility();
  }

  bool get _isNearEnd =>
      _scrollController.hasClients &&
      _scrollController.position.extentAfter <= AppConstants.scrollThresholdPx;

  void _checkBackToTopVisibility() {
    final shouldShow = _scrollController.offset > 500;
    if (shouldShow != _showBackToTop) {
      setState(() => _showBackToTop = shouldShow);
    }
  }

  void _openSeries(Series series) => Navigator.of(
    context,
  ).push(AppTransitions.slideUp(SeriesDetailScreen(series: series)));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([LocalizationService(), SettingsManager()]),
      builder: (context, _) {
        final settings = SettingsManager();
        final isLandscape =
            MediaQuery.orientationOf(context) == Orientation.landscape;
        final isGrid = settings.newsListColumns > 1 && isLandscape;

        return Scaffold(
          backgroundColor: context.colors.background,
          appBar: _buildAppBar(settings, isLandscape),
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
              SafeArea(
                child: ListenableBuilder(
                  listenable: _feed,
                  builder: (context, _) => _buildBody(context, isGrid ? 2 : 1),
                ),
              ),
              maxWidth: isGrid ? double.infinity : 800,
            ),
          ),
          floatingActionButton: _showBackToTop ? _backToTopButton() : null,
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(SettingsManager settings, bool isLandscape) {
    final l10n = LocalizationService();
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
              onPressed: () => settings.setNewsListColumns(
                settings.newsListColumns == 1 ? 2 : 1,
              ),
            ),
          ),
        const SettingsAppBarButton(),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildBody(BuildContext context, int columns) {
    final filters = NewsFilterBar(feed: _feed);
    final scrollsAway = isShortScreen(context);
    return Column(
      children: [
        if (!scrollsAway) filters,
        Expanded(
          child: MbRefreshIndicator(
            onRefresh: _onRefresh,
            child: NewsFeedView(
              feed: _feed,
              scroll: _scrollController,
              columns: columns,
              header: scrollsAway ? filters : null,
              onOpenArticle: (news) => ExternalLinks.openInApp(news.url),
              onOpenSeries: _openSeries,
            ),
          ),
        ),
      ],
    );
  }

  Widget _backToTopButton() => WidgetUtils.tooltip(
    message: LocalizationService().translate('back_to_top'),
    child: FloatingActionButton(
      onPressed: () => _scrollController.animateTo(
        0,
        duration: AppConstants.mediumAnimationDuration,
        curve: Curves.easeInOut,
      ),
      backgroundColor: context.colors.accent,
      child: Icon(Icons.arrow_upward, color: context.colors.background),
    ),
  );
}
