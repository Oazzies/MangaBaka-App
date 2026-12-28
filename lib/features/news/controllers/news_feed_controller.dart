import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';

part 'news_feed_pages_part.dart';

typedef NewsDay = ({DateTime? day, List<News> items});
typedef NewsFilter = (NewsKind? kind, bool onlyLibrary);

/// The news feed's paging and filters, shared by the phone and desktop screens. Each kind is a
/// feed of its own; the library is matched on the device, because the API has no filter for it.
class NewsFeedController extends ChangeNotifier {
  static final _logger = LoggingService.logger;

  /// One release list carries up to ninety series, so a full page of them is megabytes.
  static const int releasesPageSize = 5;

  /// A small library would otherwise page through years of news for a handful of matches.
  static const int _pagesPerLook = 5;

  /// New matches after which a look through the news pauses.
  static const int enough = 8;

  final NewsService _service;
  final int pageSize;
  final LatestRequest _request = LatestRequest();
  late final StreamSubscription<List<LibraryEntry>> _librarySub;

  NewsFeedController({
    required NewsService service,
    required LibraryService library,
    this.pageSize = AppConstants.defaultPageLimit,
  }) : _service = service {
    _librarySub = library.watchEntriesFromDb().listen(
      (entries) => _setLibrary({for (final e in entries) e.series.id}),
      onError: (Object _) => _setLibrary(_libraryIds ?? const {}),
    );
  }

  final Map<NewsKind?, _Pages> _feeds = {};
  _Pages get _feed => _feeds[_kind] ??= _Pages();

  /// Null shows every kind.
  NewsKind? _kind;
  NewsKind? get kind => _kind;

  bool _onlyLibrary = false;
  bool get onlyLibrary => _onlyLibrary;

  /// Null until the library has answered.
  Set<String>? _libraryIds;
  Set<String> get libraryIds => _libraryIds ?? const {};
  bool get libraryIsEmpty => _libraryIds?.isEmpty ?? false;

  /// What was on screen before a filter that has nothing to show yet.
  List<News> _held = const [];
  NewsFilter _heldFilter = (null, false);

  /// The filter that [items] are of, which trails the picked one while earlier articles stay up.
  NewsFilter get shownFilter => pending ? _heldFilter : (_kind, _onlyLibrary);

  void _hold() {
    _heldFilter = shownFilter;
    _held = items;
  }

  List<News>? _picked;
  List<News> get _ofFilter => _picked ??= List.unmodifiable(
    _onlyLibrary
        ? _feed.items.where((n) => n.series.any((s) => inLibrary(s.id)))
        : _feed.items,
  );

  List<News> get items => pending ? _held : _ofFilter;

  List<NewsDay>? _days;
  List<NewsDay> get days => _days ??= _daysOf(items);

  /// Everything loaded of the full feed, whatever is picked.
  List<News> get unfiltered => _feeds[null]?.items ?? const [];

  bool inLibrary(String seriesId) => libraryIds.contains(seriesId);

  bool get hasMore => _feed.hasMore;

  /// True from the first frame on, before [start] has got to it.
  bool _refreshing = true;

  /// Page one is loading, over cached or older items when there are any.
  bool get refreshing => _refreshing;

  /// Loading because another filter was picked, with the articles it already had or the earlier
  /// ones still on screen.
  bool get switching =>
      _refreshing && _switching || pending && _held.isNotEmpty;
  bool _switching = false;

  bool _loadingMore = false;
  bool get loadingMore => _loadingMore;

  bool _loadMoreFailed = false;
  bool get loadMoreFailed => _loadMoreFailed;

  /// Pages gone through for the library since it was last asked for.
  int _looked = 0;
  bool get _mayLook => !_onlyLibrary || _looked < _pagesPerLook;

  bool get _hasNext =>
      hasMore &&
      _errorKey == null &&
      !_loadMoreFailed &&
      (!_onlyLibrary || (_libraryIds?.isNotEmpty ?? false));

  /// The look through the news paused, and goes on with [loadMore].
  bool get canLookFurther =>
      _hasNext && !_mayLook && !_refreshing && !_loadingMore;

  /// The filter has found nothing yet, but may in a moment.
  bool get pending =>
      _ofFilter.isEmpty &&
      (_refreshing ||
          _loadingMore ||
          (_onlyLibrary && (_libraryIds == null || (_hasNext && _mayLook))));

  /// [pending], with no earlier articles to show meanwhile.
  bool get waiting => pending && _held.isEmpty;

  /// Set only when there is nothing on screen to keep.
  String? _errorKey;
  String? get errorKey => _errorKey;

  bool _disposed = false;

  /// Shows the cached first page while the live one loads.
  Future<void> start() async {
    final cached = await _service.getCachedNews();
    if (_disposed) return;
    final all = _feeds[null] ??= _Pages();
    if (cached.isNotEmpty && all.items.isEmpty) {
      all.replace(cached);
      _notify();
    }
    await refresh();
  }

  /// Always runs: a page still loading is dropped rather than blocking the refresh.
  Future<void> refresh() {
    for (final feed in _feeds.values) {
      feed.isStale = true;
    }
    _switching = false;
    return _loadFirst();
  }

  Future<void> setKind(NewsKind? kind) async {
    if (kind == _kind) return;
    _hold();
    _request.invalidate();
    _refreshing = false;
    _loadingMore = false;
    _loadMoreFailed = false;
    _errorKey = null;
    _looked = 0;
    _kind = kind;
    final feed = _feed;
    if (kind != null && feed.items.isEmpty) {
      // Both feeds run newest first, so these are the start of this one.
      feed.replace([
        for (final n in unfiltered)
          if (n.kind == kind) n,
      ]);
    }
    if (feed.isStale) {
      _switching = true;
      return _loadFirst();
    }
    _notify();
  }

  void setOnlyLibrary(bool value) {
    if (value == _onlyLibrary) return;
    _hold();
    _onlyLibrary = value;
    _looked = 0;
    _loadMoreFailed = false;
    if (_loadingMore) {
      _request.invalidate();
      _loadingMore = false;
    }
    _notify();
  }

  Future<void> _loadFirst() async {
    final ticket = _request.begin();
    final feed = _feed;
    _refreshing = true;
    _loadingMore = false;
    _loadMoreFailed = false;
    _errorKey = null;
    _looked = 0;
    _notify();
    try {
      final page = await _fetch(1);
      if (!_isCurrent(ticket)) return;
      _hold();
      feed
        ..next = 1
        ..take(page, limit: _limit);
    } catch (e, st) {
      if (!_isCurrent(ticket)) return;
      _logger.severe('News refresh failed', e, st);
      if (feed.items.isEmpty) _errorKey = ErrorMessages.keyFor(e);
    }
    _refreshing = false;
    _notify();
  }

  Future<void> loadMore() {
    if (!_loadingMore) _looked = 0;
    return fill();
  }

  /// For a screen that shows the end of the list. Never wakes a paused look.
  Future<void> fill() async {
    if (_refreshing || _loadingMore || !_hasNext || !_mayLook) return;
    final ticket = _request.begin();
    final feed = _feed;
    final before = _ofFilter.length;
    _loadingMore = true;
    _notify();
    try {
      do {
        final page = await _fetch(feed.next);
        if (!_isCurrent(ticket)) return;
        feed.take(page, limit: _limit);
        _looked++;
        _notify();
      } while (_onlyLibrary &&
          _hasNext &&
          _mayLook &&
          _ofFilter.length - before < enough);
      if (_ofFilter.length - before >= enough) _looked = 0;
    } catch (e, st) {
      if (!_isCurrent(ticket)) return;
      _logger.warning('News page ${feed.next} failed', e, st);
      if (_ofFilter.isEmpty) {
        _errorKey = ErrorMessages.keyFor(e);
      } else {
        _loadMoreFailed = true;
      }
    }
    _loadingMore = false;
    _notify();
  }

  /// Goes on at the page that failed.
  Future<void> retry() {
    if (_feed.items.isEmpty) return refresh();
    _errorKey = null;
    _loadMoreFailed = false;
    return loadMore();
  }

  int get _limit => _kind == NewsKind.releases ? releasesPageSize : pageSize;

  Future<List<News>> _fetch(int page) =>
      _service.fetchNews(page: page, limit: _limit, kind: _kind);

  bool _isCurrent(int ticket) => !_disposed && _request.isCurrent(ticket);

  void _setLibrary(Set<String> ids) {
    if (setEquals(ids, _libraryIds)) return;
    _libraryIds = ids;
    _notify();
  }

  void _notify() {
    _picked = null;
    _days = null;
    if (_ofFilter.isNotEmpty) _errorKey = null;
    if (!pending) _held = const [];
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _librarySub.cancel();
    _request.invalidate();
    super.dispose();
  }
}
