import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/content_rating_filter.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/profile/models/reading_month.dart';
import 'package:mangabaka_app/features/profile/services/reading_history_service.dart';

enum ReadingMetric { chapters, volumes }

/// The last twelve months of reading. What was loaded stays while a reload runs or fails.
class ReadingHistoryController extends ChangeNotifier {
  static const int _monthCount = 12;

  final ReadingHistoryService _history;
  final DateTime Function() _clock;
  final LatestRequest _request = LatestRequest();

  List<ReadingMonth> _months = const [];
  bool _loaded = false;
  Object? _error;
  ReadingMetric? _metric;
  bool _disposed = false;

  ReadingHistoryController(this._history, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  List<ReadingMonth> get months => _months;
  bool get loaded => _loaded;
  Object? get error => _error;

  /// Volumes only for someone who tracks nothing else, until they pick one.
  ReadingMetric get metric =>
      _metric ??
      (_months.isNotEmpty && _months.every((m) => m.chapters == 0)
          ? ReadingMetric.volumes
          : ReadingMetric.chapters);

  set metric(ReadingMetric value) {
    if (value == _metric) return;
    _metric = value;
    _notify();
  }

  Future<void> load() async {
    final ticket = _request.begin();
    if (_error != null) {
      _error = null;
      _notify();
    }
    final now = _clock();
    final first = DateTime(now.year, now.month - _monthCount + 1);
    try {
      // While last year's review is on the profile, as far back as that reads.
      final cards = await _history.since(
        now.month <= DateTime.february ? DateTime(now.year - 1) : first,
      );
      if (_disposed || !_request.isCurrent(ticket)) return;
      final hidden = ContentRatingFilter.excludedByPreference().toSet();
      _months = readingPerMonth(
        cards.where(
          (c) => !hidden.contains(c.series.contentRating.toLowerCase()),
        ),
        first: first,
        last: now,
      );
      _loaded = true;
    } catch (e, st) {
      LoggingService.logger.warning('Reading history failed to load', e, st);
      if (_disposed || !_request.isCurrent(ticket)) return;
      if (!_loaded) _error = e;
    }
    _notify();
  }

  /// Forgets everything, for the next account; a load in flight is dropped.
  void clear() {
    _request.invalidate();
    _months = const [];
    _loaded = false;
    _error = null;
    _metric = null;
    _notify();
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
