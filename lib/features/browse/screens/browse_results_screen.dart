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
import 'package:mangabaka_app/features/browse/controllers/browse_results_controller.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_list_controls.dart';
import 'package:mangabaka_app/features/browse/widgets/browse_app_bar.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_chips_row.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_results_helpers.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_filter_sheet_launcher.dart';
import 'package:mangabaka_app/features/browse/widgets/search/section_search_app_bar.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';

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
  final Map<String, dynamic> params;

  /// For a section with an endpoint of its own; null searches the whole database.
  final SeriesPageSource? source;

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
    this.params = const {},
    this.source,
    super.key,
  });

  @override
  State<BrowseResultsScreen> createState() => _BrowseResultsScreenState();
}

class _BrowseResultsScreenState extends State<BrowseResultsScreen> {
  late final SeriesListDeps _listDeps = SeriesListDeps.fromLocator();
  late final ScrollController _scrollController;
  late final BrowseResultsController _controller;
  final FocusNode _searchFocus = FocusNode();
  bool _searching = false;
  bool _showBackToTop = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
    _controller = BrowseResultsController(
      source: widget.source ?? getIt<SeriesSearchService>().searchSeries,
      excludeUserId: _excludeUserId,
      query: BrowseResultsQuery(
        sortBy: widget.sortBy,
        type: widget.type,
        staff: widget.staff,
        publisher: widget.publisher,
        publisherId: widget.publisherId,
        genre: widget.genre,
        tagId: widget.tagId,
        params: widget.params,
        randomSeed: widget.randomSeed,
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
    _searchFocus.dispose();
    super.dispose();
  }

  static String? _excludeUserId() {
    if (!SettingsManager().hideLibrarySeriesInBrowse) return null;
    final auth = getIt<ProfileAuthService>();
    return auth.isLoggedIn ? auth.cachedProfile?.id.replaceAll('-', '') : null;
  }

  void _enterSearch() {
    setState(() => _searching = true);
    _searchFocus.requestFocus();
  }

  void _exitSearch() {
    setState(() => _searching = false);
    _controller.clearSearch();
  }

  void _openFilters() => SearchFilterSheetLauncher.show(
    context,
    initialFilters: _controller.filters,
    relevanceOnly: _controller.text.isNotEmpty,
    showPublisher: widget.publisher == null && widget.publisherId == null,
    onApply: _controller.setFilters,
  );

  bool _wasReplacing = false;

  void _onResults() {
    if (!mounted) return;
    setState(() {});
    // The list scrolls up once the new results are in, not while the old ones are still read.
    if (_wasReplacing &&
        !_controller.isReplacing &&
        _scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    _wasReplacing = _controller.isReplacing;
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
      AppTransitions.slideUp(SeriesDetailScreen(series: series)),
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
        final l10n = LocalizationService();
        final desktop = DesktopLayout.isActive(context);
        return SectionSearchScope(
          searching: _searching,
          onSearch: _enterSearch,
          onExit: _exitSearch,
          child: Scaffold(
            backgroundColor: context.colors.background,
            appBar: SectionSearchAppBar(
              title: BrowseResultsHelpers.buildTitleText(
                l10n: l10n,
                sortType: widget.sortType,
                staff: widget.staff,
                publisher: widget.publisher,
                titleRefinement: widget.titleRefinement,
              ),
              searching: _searching,
              onSearch: _enterSearch,
              clearance: desktop ? DesktopTokens.windowControlsClearance : 4,
              field: SectionSearchField(
                focusNode: _searchFocus,
                onChanged: _controller.onTextChanged,
                onSubmitted: _controller.submitText,
                onExit: _exitSearch,
                onFilterTap: _openFilters,
                filtersActive: !_controller.filters.isEmpty,
              ),
              actions: [
                if (desktop)
                  DesktopListStyleToggle(scope: DesktopListScope.browse),
              ],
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
                        child: Column(
                          children: [
                            SizedBox(
                              height: 2,
                              child: _controller.isReplacing
                                  ? LinearProgressIndicator(
                                      backgroundColor: Colors.transparent,
                                      color: context.colors.accent,
                                    )
                                  : null,
                            ),
                            if (_searching) _searchSummary(l10n),
                            Expanded(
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
                                sortBy: _controller.sortBy ?? '',
                                scrollController: _scrollController,
                                onRetry: _controller.reload,
                                onSeriesTap: _navigateToDetail,
                                deps: _listDeps,
                              ),
                            ),
                          ],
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
          ),
        );
      },
    );
  }

  Widget _searchSummary(LocalizationService l10n) => FilterChipsRow(
    filters: _controller.filters,
    onFiltersChanged: _controller.setFilters,
    metadata: getIt<MetadataService>(),
    relevanceOnly: _controller.text.isNotEmpty,
    leading: BrowseResultCount(
      total: _controller.total,
      isCapped: false,
      typeLabel: l10n.translate('series'),
    ),
  );
}
