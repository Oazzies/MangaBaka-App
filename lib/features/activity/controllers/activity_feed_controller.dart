import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/content_rating_filter.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/models/activity_query.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';

typedef ActivityLoader =
    Future<ActivityPage> Function(
      ActivityQuery query,
      String? cursor,
      int limit,
    );

/// One [query] for the controller's life: every cursor goes out with the filters it came from.
class ActivityFeedController extends ChangeNotifier {
  final ActivityLoader _load;
  final ActivityQuery query;
  final int pageSize;
  final bool Function(ActivityCard card)? keep;

  ActivityFeedController({
    required ActivityLoader load,
    required this.query,
    this.pageSize = ActivityService.pageMax,
    this.keep,
  }) : _load = load;

  // A server rating filter hides removals and delays adds on the owner feed, so drop them here.
  factory ActivityFeedController.own(
    ActivityService service, {
    int pageSize = ActivityService.pageMax,
  }) {
    final hidden = ContentRatingFilter.excludedByPreference().toSet();
    return ActivityFeedController(
      query: const ActivityQuery(),
      pageSize: pageSize,
      keep: (card) =>
          card is! ActivitySeriesCard ||
          !hidden.contains(card.series.contentRating.toLowerCase()),
      load: (query, cursor, limit) =>
          service.mine(query: query, cursor: cursor, limit: limit),
    );
  }

  final List<ActivityCard> _cards = [];
  String? _cursor;
  bool _hasMore = true;
  bool _loading = false;
  bool _loadedOnce = false;
  bool _replacing = false;
  Object? _error;
  int _generation = 0;
  bool _disposed = false;
  bool _restartSpent = false;
  bool _failedReplace = false;

  List<ActivityCard> get cards => List.unmodifiable(_cards);
  bool get loading => _loading;
  bool get hasMore => _hasMore;
  Object? get error => _error;

  bool get initialLoading => _loading && !_loadedOnce;

  /// A restart from the newest cards while older ones are still on screen.
  bool get refreshing => _loading && _replacing && _loadedOnce;

  /// Restarts from the newest cards; what is on screen stays until the new page replaces it.
  Future<void> refresh() {
    _restartSpent = false;
    return _fetch(replace: true);
  }

  Future<void> retry() => _failedReplace ? refresh() : loadMore();

  /// Forgets every card, for the next account; a load in flight is dropped.
  void clear() {
    _generation++;
    _cards.clear();
    _cursor = null;
    _hasMore = true;
    _loading = false;
    _loadedOnce = false;
    _error = null;
    _restartSpent = false;
    _failedReplace = false;
    _notify();
  }

  Future<void> loadMore() async {
    if (_loading || !_hasMore || !_loadedOnce) return;
    await _fetch(replace: false);
  }

  Future<void> _fetch({required bool replace}) async {
    if (_disposed) return;
    final generation = ++_generation;
    final cursor = replace ? null : _cursor;
    _loading = true;
    _replacing = replace;
    _error = null;
    _notify();
    try {
      final page = await _load(query, cursor, pageSize);
      if (_disposed || generation != _generation) return;
      if (replace) _cards.clear();
      final seen = {for (final c in _cards) c.id};
      final keep = this.keep;
      _cards.addAll(
        page.cards.where((c) => (keep == null || keep(c)) && seen.add(c.id)),
      );
      if (cursor != null) _restartSpent = false;
      _cursor = page.cursor;
      _hasMore = page.hasMore;
      _loadedOnce = true;
      _loading = false;
      _notify();
    } catch (e, st) {
      if (_disposed || generation != _generation) return;
      _loading = false;
      if (cursor != null &&
          !_restartSpent &&
          e is ApiException &&
          e.statusCode == 400) {
        LoggingService.logger.warning('Activity cursor refused; restarting');
        _restartSpent = true;
        return _fetch(replace: true);
      }
      LoggingService.logger.warning('Activity failed to load', e, st);
      _failedReplace = replace;
      _error = e;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
