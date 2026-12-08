import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_results_body.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_controller.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_results_controller.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_results_helpers.dart';

class BrowseResultsScreen extends StatefulWidget {
  final String sortType;
  final String sortBy;
  final String? type;
  final String? staff;
  final String? publisher;

  /// Exact, unlike [publisher], which matches by name and still titles the screen.
  final String? publisherId;

  final String? genre;

  final String? titleRefinement;

  final String? tagId;
  final double? randomSeed;

  const BrowseResultsScreen({
    required this.sortType,
    required this.sortBy,
    this.type,
    this.staff,
    this.publisher,
    this.publisherId,
    this.genre,
    this.titleRefinement,
    this.tagId,
    this.randomSeed,
    super.key,
  });

  String get heroTagPrefix {
    if (staff != null) {
      return 'staff_${staff!.replaceAll(' ', '_')}';
    }
    if (publisher != null) {
      return 'publisher_${publisher!.replaceAll(' ', '_')}';
    }
    return 'browse_${sortType.replaceAll(' ', '_')}';
  }

  @override
  State<BrowseResultsScreen> createState() => _BrowseResultsScreenState();
}

class _BrowseResultsScreenState extends State<BrowseResultsScreen> {
  late final SeriesListDeps _listDeps = SeriesListDeps.fromLocator();
  late final ScrollController _scrollController;
  late final BrowseResultsController _controller;

  bool _showBackToTop = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
    _controller = BrowseResultsController(
      search: getIt<SeriesSearchService>(),
      excludeUserId: _excludeUserId,
      query: BrowseResultsQuery(
        sortBy: widget.sortBy,
        type: widget.type,
        staff: widget.staff,
        publisher: widget.publisher,
        publisherId: widget.publisherId,
        genre: widget.genre,
        tagId: widget.tagId,
        randomSeed: widget.sortBy == 'random'
            ? widget.randomSeed ?? BrowseController.generateRandomSeed()
            : null,
      ),
    )..addListener(_onResults);
    _controller.reload();
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onResults)
      ..dispose();
    _scrollController.dispose();
    super.dispose();
  }

  static String? _excludeUserId() {
    if (!SettingsManager().hideLibrarySeriesInBrowse) return null;
    final auth = getIt<ProfileAuthService>();
    if (!auth.isLoggedIn) return null;
    return auth.cachedProfile?.id.replaceAll('-', '');
  }

  void _onResults() {
    if (!mounted) return;
    setState(() {});
    // A page that fits on screen fires no scroll event, so check for the next one now.
    if (_controller.hasMore && !_controller.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onScroll();
      });
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final isNearEnd =
        _scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent -
            AppConstants.scrollThresholdPx;
    if (isNearEnd) _controller.loadMore();

    final showBackToTop = _scrollController.offset > 500;
    if (showBackToTop != _showBackToTop) {
      setState(() {
        _showBackToTop = showBackToTop;
      });
    }
  }

  void _navigateToDetail(Series series) {
    Navigator.push(
      context,
      AppTransitions.slideUp(
        SeriesDetailScreen(series: series, heroTagPrefix: widget.heroTagPrefix),
      ),
    );
  }

  void _scrollToTop() {
    _scrollController.animateTo(
      0,
      duration: AppConstants.mediumAnimationDuration,
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService(),
      builder: (context, _) {
        return Scaffold(
          backgroundColor: context.colors.background,
          appBar: BrowseResultsAppBar(
            title: BrowseResultsHelpers.buildTitleText(
              l10n: LocalizationService(),
              sortType: widget.sortType,
              staff: widget.staff,
              publisher: widget.publisher,
              titleRefinement: widget.titleRefinement,
            ),
          ),
          body: ListenableBuilder(
            listenable: SettingsManager(),
            builder: (context, _) {
              final isGrid = SettingsManager().resolvedBrowseListStyle.isGrid;

              return NotificationListener<ScrollMetricsNotification>(
                onNotification: (notification) {
                  _onScroll();
                  return false;
                },
                child: WidgetUtils.responsiveConstraint(
                  SafeArea(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: BrowseResultsBody(
                        error: _controller.errorKey == null
                            ? null
                            : LocalizationService().translate(
                                _controller.errorKey!,
                              ),
                        isLoading: _controller.isLoading,
                        loadMoreFailed: _controller.loadMoreFailed,
                        onRetryLoadMore: _controller.retryLoadMore,
                        results: _controller.results,
                        sortBy: widget.sortBy,
                        scrollController: _scrollController,
                        onRetry: _controller.reload,
                        onSeriesTap: _navigateToDetail,
                        heroTagPrefix: widget.heroTagPrefix,
                        deps: _listDeps,
                      ),
                    ),
                  ),
                  maxWidth: isGrid ? double.infinity : 800,
                ),
              );
            },
          ),
          floatingActionButton: _showBackToTop
              ? FloatingActionButton(
                  onPressed: _scrollToTop,
                  backgroundColor: context.colors.accent,
                  child: Icon(
                    Icons.arrow_upward_rounded,
                    color: context.colors.background,
                  ),
                )
              : null,
        );
      },
    );
  }
}
