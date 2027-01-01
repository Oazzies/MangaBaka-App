import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/activity/controllers/activity_feed_controller.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/models/activity_query.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';

/// The user's own activity with one series, and the library entry holding the dates no card has.
class SeriesHistoryController {
  final ActivityService _service;
  final int seriesId;

  SeriesHistoryController({
    required ActivityService service,
    required this.seriesId,
  }) : _service = service;

  late final ActivityFeedController feed = ActivityFeedController(
    query: ActivityQuery(seriesIds: [seriesId]),
    keep: (card) => card is ActivitySeriesCard,
    load: _load,
  );

  EntryValues _entry = EntryValues.empty;

  /// Set before [feed] reports its first cards, so the dates never push them down.
  EntryValues get entry => _entry;

  Future<ActivityPage> _load(
    ActivityQuery query,
    String? cursor,
    int limit,
  ) async {
    final entry = cursor == null ? _readEntry() : null;
    final page = await _service.mine(
      query: query,
      cursor: cursor,
      limit: limit,
    );
    _entry = await entry ?? _entry;
    return page;
  }

  Future<EntryValues?> _readEntry() async {
    try {
      return await _service.entry(seriesId);
    } catch (e, st) {
      LoggingService.logger.warning('History dates failed to load', e, st);
      return null;
    }
  }

  void dispose() => feed.dispose();
}
