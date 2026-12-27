import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/widgets/search/ghost_text_editing_controller.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_results.dart';
import 'package:mangabaka_app/features/browse/models/browse_type.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/services/barcode_search.dart';
import 'package:mangabaka_app/features/browse/services/browse_search_gateway.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/staff/models/staff.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_link.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_lookup_exception.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_link_parser.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_lookup_service.dart';

part 'browse_fetch_part.dart';
part 'browse_source_part.dart';

class BrowseController extends ChangeNotifier {
  static final _logger = LoggingService.logger;

  static const double _backToTopOffset = 500;

  final BrowseSearchGateway _gateway;
  final BarcodeSearch _barcode;
  final SourceLookupService _sourceLookup;
  final bool _ownsSourceLookup;

  static const Duration sourceLinkDebounce = Duration(milliseconds: 400);
  Timer? _sourceLinkTimer;
  final BrowseResults _results = BrowseResults();

  final ScrollController scrollController = ScrollController();
  /// A ghost controller, or the search field would fall back to one of its own and never see this one.
  final GhostTextEditingController searchController =
      GhostTextEditingController();

  BrowseController({
    BrowseSearchGateway? gateway,
    BarcodeSearch? barcodeSearch,
    SourceLookupService? sourceLookup,
  }) : _gateway = gateway ?? BrowseSearchGateway(),
       _barcode = barcodeSearch ?? BarcodeSearch(),
       _sourceLookup = sourceLookup ?? SourceLookupService(),
       _ownsSourceLookup = sourceLookup == null {
    scrollController.addListener(_onScroll);
    searchController.addListener(_syncSortsByRelevance);
  }

  final ValueNotifier<bool> _sortsByRelevance = ValueNotifier(false);

  /// The API ranks a text search by relevance alone, so the sort controls offer only that.
  ValueListenable<bool> get sortsByRelevance => _sortsByRelevance;

  void _syncSortsByRelevance() =>
      _sortsByRelevance.value = searchController.text.trim().isNotEmpty;

  BrowseType _currentType = BrowseType.series;
  BrowseType get currentType => _currentType;

  List<Series> get seriesResults => _results.series;
  List<Publisher> get publisherResults => _results.publishers;
  List<Staff> get staffResults => _results.staff;

  List<dynamic> get searchResults => _results.forType(_currentType);

  int get totalResults => _results.total;
  bool get isTotalCapped => _results.isTotalCapped;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isLoadingMore = false;
  bool get isLoadingMore => _isLoadingMore;

  String? _error;
  String? get error => _error;

  /// False when retrying gives the same answer, as for a link with no series.
  bool _errorRetryable = true;
  bool get errorRetryable => _errorRetryable;

  String _currentSearchQuery = '';
  String get currentSearchQuery => _currentSearchQuery;

  /// The query the loaded pages answer; the field may hold unsubmitted text.
  String _activeQuery = '';

  bool _loadMoreFailed = false;
  bool get loadMoreFailed => _loadMoreFailed;

  SearchFilters _currentFilters = SearchFilters();
  SearchFilters get currentFilters => _currentFilters;

  /// Bumped on every context change; an in-flight page from an older generation is dropped.
  int _requestGeneration = 0;

  bool get isSearchMode =>
      _currentSearchQuery.trim().isNotEmpty ||
      !_currentFilters.isEmpty ||
      _isLoading ||
      _error != null ||
      searchResults.isNotEmpty;

  bool _showBackToTop = false;
  bool get showBackToTop => _showBackToTop;

  /// Publishers are browsable without a query, so that tab always has a search context.
  bool _hasSearchContext(String query) =>
      _currentType == BrowseType.publishers ||
      query.isNotEmpty ||
      _currentFilters.toMap().isNotEmpty;

  /// A `PublisherSearchService` sort; null is relevance when searching, most series when browsing.
  String? _publisherSort;
  String? get publisherSort => _publisherSort;

  void setPublisherSort(String? sort) {
    if (_publisherSort == sort) return;
    _publisherSort = sort;
    if (_currentType == BrowseType.publishers) searchSeries();
    notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    // Stales in-flight pages so none touches state or notifies after disposal.
    _requestGeneration++;
    scrollController.removeListener(_onScroll);
    scrollController.dispose();
    searchController.removeListener(_syncSortsByRelevance);
    searchController.dispose();
    _sortsByRelevance.dispose();
    _sourceLinkTimer?.cancel();
    if (_ownsSourceLookup) _sourceLookup.dispose();
    super.dispose();
  }

  void _onScroll() {
    // Two attached positions means a mid-route rebuild; reading `position` would throw.
    if (!scrollController.hasClients ||
        scrollController.positions.length != 1) {
      return;
    }

    final isNearEnd =
        scrollController.position.pixels >=
        scrollController.position.maxScrollExtent -
            AppConstants.scrollThresholdPx;

    if (isNearEnd &&
        _results.hasMore &&
        !_isLoadingMore &&
        !_loadMoreFailed &&
        _hasSearchContext(_activeQuery)) {
      loadMoreResults();
    }

    final showBackToTop = scrollController.offset > _backToTopOffset;
    if (showBackToTop == _showBackToTop) return;
    _showBackToTop = showBackToTop;
    notifyListeners();
  }

  void checkScroll() => _onScroll();

  void scrollToTop() {
    scrollController.animateTo(
      0,
      duration: AppConstants.mediumAnimationDuration,
      curve: Curves.easeInOut,
    );
  }

  void resetSearchState() {
    _logger.fine('Resetting search state');
    _requestGeneration++;
    _results.clear();
    _error = null;
    _currentSearchQuery = '';
    _activeQuery = '';
    _loadMoreFailed = false;
    _isLoading = false;
    _isLoadingMore = false;
    notifyListeners();
  }

  void setType(BrowseType type) {
    if (_currentType == type) return;
    _logger.info('Switching browse type to: $type');
    _currentType = type;
    if (_hasSearchContext(_currentSearchQuery)) {
      // The other tab's results cannot stand in for this tab's while it loads.
      _results.clear();
      searchSeries();
    } else {
      resetSearchState();
    }
  }

  /// Text waits for submit; a tracker link resolves as soon as it is pasted or typed.
  void updateSearchQuery(String text) {
    final previous = _currentSearchQuery;
    _currentSearchQuery = text;
    if (_scheduleSourceLookupImpl(this, previous, text)) return;
    if (text.isNotEmpty) return;
    if (_currentFilters.toMap().isEmpty) {
      _currentType == BrowseType.publishers
          ? searchSeries()
          : resetSearchState();
    } else if (_activeQuery.trim().isNotEmpty) {
      // The relevance-ranked results would otherwise stay under the restored sort.
      searchSeries();
    }
  }

  /// Leaving search in one step, so no intermediate state fires its own request.
  void exitSearch() {
    searchController.clear();
    _currentFilters = SearchFilters();
    // Without a search there are no tabs to leave Publishers or Staff by.
    _currentType = BrowseType.series;
    resetSearchState();
  }

  void updateFilters(SearchFilters filters) {
    _logger.info('Filters updated: ${filters.toMap()}');
    _currentFilters = filters;
    // Publishers and Staff tabs are disabled while filters are set, so an active one falls back.
    if (!filters.isEmpty &&
        (_currentType == BrowseType.publishers ||
            _currentType == BrowseType.staff)) {
      _currentType = BrowseType.series;
    }
    searchSeries();
  }

  void startTagSearch(List<String> tagIds) {
    _logger.info('Starting tag search with tag IDs: $tagIds');
    _startFilteredSearch(SearchFilters(tag: tagIds));
  }

  void startGenreSearch(String genre) {
    _logger.info('Starting genre search with genre: $genre');
    _startFilteredSearch(SearchFilters(genre: [genre]));
  }

  void startSearchWithFilters(SearchFilters filters) {
    _logger.info('Starting search with filters: ${filters.toMap()}');
    _startFilteredSearch(filters);
  }

  void startQuerySearch(String query, SearchFilters filters) {
    searchController.text = query;
    _currentSearchQuery = query;
    _currentType = BrowseType.series;
    _currentFilters = filters;
    searchSeries();
  }

  /// Clears the query: these come from chip taps, where a leftover query would narrow results.
  void _startFilteredSearch(SearchFilters filters) {
    searchController.clear();
    _currentSearchQuery = '';
    _currentType = BrowseType.series;
    _currentFilters = filters;
    searchSeries();
  }

  void _notify() => notifyListeners();

  Future<void> searchSeries() => _searchSeriesImpl(this);

  /// The series a submitted tracker link resolved to, for the screen to open; null for text.
  Future<Series?> submitSearch() => _submitSearchImpl(this);

  Future<void> loadMoreResults() => _loadMoreResultsImpl(this);

  Future<void> retryLoadMore() {
    _loadMoreFailed = false;
    return loadMoreResults();
  }

  static double generateRandomSeed() => Random().nextDouble();

  /// Returns null on success, or the localisation key of the error for the UI to show.
  Future<String?> handleBarcodeScan(String isbn) =>
      _handleBarcodeScanImpl(this, isbn);
}
