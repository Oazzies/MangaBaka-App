import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/browse/models/browse_type.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/publisher_sort_sheet.dart';
import 'package:mangabaka_app/features/browse/widgets/results/back_to_top_button.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_summary.dart';
import 'package:mangabaka_app/features/browse/widgets/search/mb_search_bar.dart';
import 'package:mangabaka_app/features/browse/widgets/search/recent_searches_panel.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_scaffold.dart';
import 'package:mangabaka_app/features/browse/widgets/shortcuts/browse_shortcuts.dart';
import 'package:mangabaka_app/features/navigation/widgets/settings_app_bar_button.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_controller.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_search.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/browse/services/camera_scan_launcher.dart';
import 'package:mangabaka_app/features/browse/services/recent_searches.dart';
import 'package:mangabaka_app/features/browse/utils/browse_helpers.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_content.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_people_results.dart';
import 'package:mangabaka_app/features/series/models/autocomplete_series_result.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_link_parser.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_lookup_service.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';

class BrowseScreen extends StatefulWidget {
  static final GlobalKey<BrowseScreenState> browseScreenKey =
      GlobalKey<BrowseScreenState>();

  const BrowseScreen({super.key});

  @override
  State<BrowseScreen> createState() => BrowseScreenState();
}

class BrowseScreenState extends State<BrowseScreen> {
  static final _logger = LoggingService.logger;

  late final BrowseController _controller;
  late final SeriesListDeps _listDeps = SeriesListDeps.fromLocator();
  late final BrowseSearch _search;

  FocusNode get searchFocusNode => _search.focus;
  BrowseController get controller => _controller;

  void enterSearchMode() => _search.open();

  Future<void> handleBarcodeScan() async {
    final isbn = await CameraScanLauncher.scan(context);
    if (isbn == null || !mounted) return;
    await _resolveScannedIsbn(isbn);
  }

  void handleResultSelected(AutocompleteSeriesResult result) {
    _logger.info('Autocomplete result selected: ${result.title}');
    RecentSearches.add(result.title);
    _navigateToDetail(BrowseHelpers.convertAutocompleteToSeries(result));
  }

  @override
  void initState() {
    super.initState();
    _controller = BrowseController(
      sourceLookup: getIt<SourceLookupService>(),
    );
    _search = BrowseSearch(
      text: _controller.searchController,
      isSearching: () => _isSearching,
      onExit: _controller.exitSearch,
    );
  }

  /// Staff has nothing to show without a query, and only its tabs lead back to the rest.
  bool get _isSearching =>
      _controller.isSearchMode || _controller.currentType != BrowseType.series;

  @override
  void dispose() {
    _search.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submitSearch() async {
    _rememberSearch();
    final series = await _controller.submitSearch();
    if (series == null || !mounted) return;
    _navigateToDetail(series);
  }

  /// Only series are looked for again by name; a tracker link leads to its series right away.
  void _rememberSearch() {
    final query = _controller.currentSearchQuery;
    if (_controller.currentType != BrowseType.series) return;
    if (SourceLinkParser.parse(query) != null) return;
    RecentSearches.add(query);
  }

  Future<void> _resolveScannedIsbn(String isbn) async {
    final errorKey = await _controller.handleBarcodeScan(isbn);
    if (!mounted) return;

    if (errorKey == null) {
      if (_controller.searchResults.isEmpty) return;
      _logger.info(
        'Successfully handled barcode scan, navigating to first result',
      );
      _navigateToDetail(_controller.searchResults.first);
      return;
    }

    _logger.warning('Barcode scan handling failed with error key: $errorKey');
    var message = LocalizationService().translate(errorKey);
    if (errorKey == 'no_series_found_for') {
      message = message.replaceAll(
        '{title}',
        _controller.searchController.text,
      );
    }
    AppSnackBar.show(context, message, isError: true);
  }

  void _navigateToBrowseResults(
    String header,
    String sortBy, {
    String? type,
    String? staff,
    String? publisher,
  }) {
    _logger.info(
      'Navigating to BrowseResults: header=$header, sortBy=$sortBy, '
      'type=$type, staff=$staff, publisher=$publisher',
    );
    _search.focus.unfocus();
    Navigator.push(
      context,
      AppTransitions.slideRight(
        BrowseResultsScreen(
          sortType: header,
          sortBy: sortBy,
          type: type,
          staff: staff,
          publisher: publisher,
        ),
      ),
    );
  }

  void _navigateToDetail(Series series) {
    _logger.info(
      'Navigating to SeriesDetail: ${series.title} (ID: ${series.id})',
    );
    // Otherwise the keyboard comes back up on return.
    _search.focus.unfocus();
    Navigator.push(
      context,
      AppTransitions.slideUp(SeriesDetailScreen(series: series)),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The tabs share one route, so back on another tab arrives here too.
    final isOpenTab = Visibility.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        LocalizationService(),
        _controller,
        _search,
      ]),
      builder: (context, _) {
        return Actions(
          actions: <Type, Action<Intent>>{
            SearchIntent: CallbackAction<SearchIntent>(
              onInvoke: (_) {
                enterSearchMode();
                return null;
              },
            ),
            RefreshIntent: CallbackAction<RefreshIntent>(
              onInvoke: (_) {
                _controller.searchSeries();
                return null;
              },
            ),
          },
          child: PopScope(
            canPop: !isOpenTab || !_search.isActive,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop && isOpenTab) _search.exit();
            },
            child: SearchScaffold(
              search: _search,
              field: _buildField,
              title: LocalizationService().translate('browse'),
              titleSize: 20,
              isPage: false,
              actions: const [SettingsAppBarButton()],
              body: NotificationListener<ScrollMetricsNotification>(
                // Arriving results or a resize can leave the list too short to ever scroll.
                onNotification: (_) {
                  _controller.checkScroll();
                  return false;
                },
                child: WidgetUtils.responsiveConstraint(_buildBody()),
              ),
              backToTop: _controller.showBackToTop
                  ? BackToTopButton(onPressed: _controller.scrollToTop)
                  : null,
            ),
          ),
        );
      },
    );
  }

  Widget _buildField(BuildContext context, VoidCallback? onBack) {
    final type = _controller.currentType;
    return MBSearchBar(
      focusNode: _search.focus,
      controller: _controller.searchController,
      initialFilters: _controller.currentFilters,
      suggestionsAllowed: type == BrowseType.series,
      suggestionsAbove: _search.position == SearchBarPosition.bottom,
      emptyPanel: type == BrowseType.series
          ? (onPicked) => RecentSearchesPanel(onPicked: onPicked)
          : null,
      sortsByRelevance: _controller.sortsByRelevance,
      onScanTap: handleBarcodeScan,
      showFilterButton: type != BrowseType.staff,
      onFilterTapOverride: type == BrowseType.publishers
          ? () => showPublisherSortSheet(
              context,
              current: _controller.publisherSort,
              onSelected: _controller.setPublisherSort,
            )
          : null,
      onResultSelected: handleResultSelected,
      onChanged: _controller.updateSearchQuery,
      prefetch: _listDeps.prefetch,
      genreLabel: getIt<MetadataService>().getGenreLabel,
      onSubmitted: (_) => _submitSearch(),
      onFilterApplied: _controller.updateFilters,
      onBackTap: onBack,
    );
  }

  Widget _buildBody() {
    return Padding(
      // Same side inset as the Library, so grid covers are the same size.
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: DerivedLayoutBuilder<bool>(
        derive: (box) => box.maxHeight >= BrowseSummary.minHeightAround,
        builder: (_, hasRoom) => Column(
          children: [
            if (hasRoom)
              BrowseSummary(
                controller: _controller,
                metadata: getIt<MetadataService>(),
              ),
            BrowseContent(
              searchResults: _controller.searchResults,
              browseType: _controller.currentType,
              isLoading: _controller.isLoading,
              isLoadingMore: _controller.isLoadingMore,
              scrollController: _controller.scrollController,
              error: _controller.error,
              onRetry: _controller.errorRetryable
                  ? _controller.searchSeries
                  : null,
              loadMoreFailed: _controller.loadMoreFailed,
              onRetryLoadMore: _controller.retryLoadMore,
              onNavigateToDetail: _navigateToDetail,
              onNavigateToResults: _navigateToBrowseResults,
              onPublisherTap: _search.focus.unfocus,
              deps: _listDeps,
              landing: switch (_controller.currentType) {
                _ when !_controller.isIdle => null,
                BrowseType.series => const BrowseShortcuts(),
                final type => BrowsePrompt(type: type),
              },
              // The body above already insets by 12, as the Library does.
              horizontalInset: 0,
            ),
          ],
        ),
      ),
    );
  }
}
