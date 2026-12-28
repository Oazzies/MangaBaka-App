import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_controller.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_results_helpers.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';

/// The section a results screen shows. A search narrows it and never leaves it.
class BrowseResultsQuery {
  final String sortBy;
  final String? type;
  final String? staff;
  final String? publisher;
  final String? publisherId;
  final String? genre;
  final String? tagId;

  final double? randomSeed;

  /// Anything else that makes the section what it is; a filter on the same param replaces it.
  final Map<String, dynamic> params;

  const BrowseResultsQuery({
    required this.sortBy,
    this.type,
    this.staff,
    this.publisher,
    this.publisherId,
    this.genre,
    this.tagId,
    this.randomSeed,
    this.params = const {},
  });
}

/// Answers a page of results; what [SeriesSearchService.searchSeries] does for the whole database.
typedef SeriesPageSource =
    Future<SeriesSearchResult> Function(
      String query, {
      String? sortBy,
      String? type,
      Map<String, dynamic>? extraParams,
    });

class BrowseResultsController extends ChangeNotifier {
  static final _logger = LoggingService.logger;

  final SeriesPageSource _source;
  final BrowseResultsQuery query;
  final String? Function() excludeUserId;
  final LatestRequest _request = LatestRequest();

  BrowseResultsController({
    required SeriesPageSource source,
    required this.query,
    required this.excludeUserId,
  }) : _source = source;

  final List<Series> _results = [];
  final Set<String> _ids = {};
  List<Series> get results => _results;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _hasMore = true;
  bool get hasMore => _hasMore;

  /// Set only when there is nothing on screen to keep; a failed later page sets [loadMoreFailed].
  String? _errorKey;
  String? get errorKey => _errorKey;

  bool _loadMoreFailed = false;
  bool get loadMoreFailed => _loadMoreFailed;

  /// How many series the last answer matched; 0 when the API did not say.
  int _total = 0;
  int get total => _total;

  String _text = '';
  String get text => _text;

  SearchFilters _filters = SearchFilters();
  SearchFilters get filters => _filters;

  /// True while the results on screen are about to be replaced, not added to.
  bool get isReplacing => _isLoading && _nextPage == 1 && _results.isNotEmpty;

  /// Null while a text query is active: the API then ranks by relevance only.
  String? get sortBy =>
      _text.isNotEmpty ? null : _filters.sortBy ?? query.sortBy;

  /// Held until a reshuffle: with a seed, `random` pages like any other sort.
  late double _randomSeed =
      query.randomSeed ?? BrowseController.generateRandomSeed();

  Timer? _debounce;
  int _nextPage = 1;
  bool _disposed = false;

  void onTextChanged(String value) {
    _debounce?.cancel();
    if (value.trim().isEmpty) return submitText('');
    _debounce = Timer(AppConstants.debounceDelay, () => submitText(value));
  }

  void submitText(String value) {
    _debounce?.cancel();
    final text = value.trim();
    if (text == _text) return;
    _text = text;
    reload();
  }

  void setFilters(SearchFilters value) {
    _filters = value;
    reload();
  }

  void clearSearch() {
    _debounce?.cancel();
    if (_text.isEmpty && _filters.isEmpty) return;
    _text = '';
    _filters = SearchFilters();
    reload();
  }

  /// False while a search or another sort ranks the list.
  bool get isRandom => sortBy == 'random';

  Future<void> reshuffle() {
    _randomSeed = BrowseController.generateRandomSeed();
    return reload();
  }

  Future<void> reload() {
    _nextPage = 1;
    _hasMore = true;
    _loadMoreFailed = false;
    return _fetch(replace: true);
  }

  Future<void> loadMore() {
    if (_isLoading || !_hasMore || _loadMoreFailed) return Future.value();
    return _fetch(replace: false);
  }

  Future<void> retryLoadMore() {
    _loadMoreFailed = false;
    return loadMore();
  }

  Future<void> _fetch({required bool replace}) async {
    final ticket = _request.begin();
    final page = _nextPage;
    _isLoading = true;
    _errorKey = null;
    _notify();

    try {
      final result = await _source(
        _text,
        sortBy: sortBy,
        type: query.type,
        extraParams: BrowseResultsHelpers.narrow(
          {
            ...query.params,
            ...BrowseResultsHelpers.buildRequestParams(
              page: page,
              sortBy: sortBy,
              staff: query.staff,
              publisherId: query.publisherId,
              publisher: query.publisher,
              genre: query.genre,
              tag: query.tagId,
              excludeUserId: excludeUserId(),
              randomSeed: _randomSeed,
            ),
          },
          _filters.copyWithSortBy(sortBy == null ? null : _filters.sortBy),
        ),
      );
      if (_disposed || !_request.isCurrent(ticket)) return;
      if (replace) {
        _results.clear();
        _ids.clear();
        // The API counts only the part it drew from, which differs per shuffle.
        _total = isRandom ? 0 : result.total;
      }
      // Rows can shift between page requests; a repeat would show twice.
      final before = _results.length;
      for (final series in result.series) {
        if (_ids.add(series.id)) _results.add(series);
      }
      final full = result.receivedCount >= AppConstants.defaultPageLimit;
      final onlyRepeats =
          !replace && result.series.isNotEmpty && _results.length == before;
      // A full page of nothing but repeats would otherwise page forever.
      _hasMore = full && !onlyRepeats;
      _nextPage = page + 1;
      _isLoading = false;
      _logger.info('Fetched results page $page (${result.series.length})');
    } catch (e, st) {
      if (_disposed || !_request.isCurrent(ticket)) return;
      _logger.severe('Failed to fetch results page $page', e, st);
      _isLoading = false;
      if (replace || _results.isEmpty) {
        _results.clear();
        _ids.clear();
        _errorKey = ErrorMessages.keyFor(e);
      } else {
        _loadMoreFailed = true;
      }
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _request.invalidate();
    super.dispose();
  }
}
