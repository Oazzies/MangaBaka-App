import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_results_helpers.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';

/// The fixed query behind a results screen; only the page changes.
class BrowseResultsQuery {
  final String sortBy;
  final String? type;
  final String? staff;
  final String? publisher;
  final String? publisherId;
  final String? genre;
  final String? tagId;

  /// Held for the screen's life: with a seed, `random` pages like any other sort.
  final double? randomSeed;

  const BrowseResultsQuery({
    required this.sortBy,
    this.type,
    this.staff,
    this.publisher,
    this.publisherId,
    this.genre,
    this.tagId,
    this.randomSeed,
  });
}

class BrowseResultsController extends ChangeNotifier {
  static final _logger = LoggingService.logger;

  final SeriesSearchService _search;
  final BrowseResultsQuery query;
  final String? Function() excludeUserId;
  final LatestRequest _request = LatestRequest();

  BrowseResultsController({
    required SeriesSearchService search,
    required this.query,
    required this.excludeUserId,
  }) : _search = search;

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

  int _nextPage = 1;
  bool _disposed = false;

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
      final result = await _search.searchSeries(
        '',
        sortBy: query.sortBy,
        type: query.type,
        extraParams: BrowseResultsHelpers.buildRequestParams(
          page: page,
          sortBy: query.sortBy,
          staff: query.staff,
          publisherId: query.publisherId,
          publisher: query.publisher,
          genre: query.genre,
          tag: query.tagId,
          excludeUserId: excludeUserId(),
          randomSeed: query.randomSeed,
        ),
      );
      if (_disposed || !_request.isCurrent(ticket)) return;
      if (replace) {
        _results.clear();
        _ids.clear();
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
    _request.invalidate();
    super.dispose();
  }
}
