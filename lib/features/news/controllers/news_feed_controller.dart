import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';

/// The news feed's paging, shared by the phone and desktop screens.
class NewsFeedController extends ChangeNotifier {
  static final _logger = LoggingService.logger;

  final NewsService _service;
  final int pageSize;
  final LatestRequest _request = LatestRequest();

  NewsFeedController({
    required NewsService service,
    this.pageSize = AppConstants.defaultPageLimit,
  }) : _service = service;

  final List<News> _items = [];
  final Set<String> _ids = {};
  List<News> get items => List.unmodifiable(_items);

  int _nextPage = 1;
  bool _hasMore = true;
  bool get hasMore => _hasMore;

  bool _refreshing = false;

  /// Page one is loading, over cached or older items when there are any.
  bool get refreshing => _refreshing;

  bool _loadingMore = false;
  bool get loadingMore => _loadingMore;

  bool _loadMoreFailed = false;
  bool get loadMoreFailed => _loadMoreFailed;

  /// Set only when there is nothing on screen to keep.
  String? _errorKey;
  String? get errorKey => _errorKey;

  bool _disposed = false;

  /// Shows the cached first page while the live one loads.
  Future<void> start() async {
    final cached = await _service.getCachedNews();
    if (_disposed) return;
    if (cached.isNotEmpty && _items.isEmpty) {
      _replace(cached);
      _notify();
    }
    await refresh();
  }

  /// Always runs: a page still loading is dropped rather than blocking the refresh.
  Future<void> refresh() async {
    final ticket = _request.begin();
    _refreshing = true;
    _loadingMore = false;
    _loadMoreFailed = false;
    _errorKey = null;
    _notify();
    try {
      final page = await _service.fetchNews(page: 1, limit: pageSize);
      if (!_isCurrent(ticket)) return;
      _replace(page);
      _hasMore = page.length >= pageSize;
      _nextPage = 2;
    } catch (e, st) {
      if (!_isCurrent(ticket)) return;
      _logger.severe('News refresh failed', e, st);
      if (_items.isEmpty) _errorKey = ErrorMessages.keyFor(e);
    }
    _refreshing = false;
    _notify();
  }

  Future<void> loadMore() async {
    if (_refreshing || _loadingMore || !_hasMore || _loadMoreFailed) return;
    final ticket = _request.begin();
    final page = _nextPage;
    _loadingMore = true;
    _notify();
    try {
      final items = await _service.fetchNews(page: page, limit: pageSize);
      if (!_isCurrent(ticket)) return;
      for (final n in items) {
        if (_ids.add(n.id)) _items.add(n);
      }
      _hasMore = items.length >= pageSize;
      _nextPage = page + 1;
    } catch (e, st) {
      if (!_isCurrent(ticket)) return;
      _logger.warning('News page $page failed', e, st);
      _loadMoreFailed = true;
    }
    _loadingMore = false;
    _notify();
  }

  Future<void> retryLoadMore() {
    _loadMoreFailed = false;
    return loadMore();
  }

  bool _isCurrent(int ticket) => !_disposed && _request.isCurrent(ticket);

  void _replace(List<News> items) {
    _items.clear();
    _ids.clear();
    for (final n in items) {
      if (_ids.add(n.id)) _items.add(n);
    }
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
