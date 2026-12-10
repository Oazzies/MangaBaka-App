import 'package:mangabaka_app/core/utils/content_rating_filter.dart';

enum ActivityWindow {
  threeHours('3h'),
  oneDay('1d');

  final String apiValue;

  const ActivityWindow(this.apiValue);
}

enum ActivityEventType {
  entryAdded('entry_added'),
  entryRemoved('entry_removed'),
  stateChange('state_change'),
  ratingChange('rating_change'),
  progressUpdate('progress_update');

  final String apiValue;

  const ActivityEventType(this.apiValue);
}

/// A cursor answers 400 when sent with other filters, so one query is fixed for a whole feed.
class ActivityQuery {
  /// Null leaves the grouping to the window the user picked for their profile.
  final ActivityWindow? window;
  final List<int> seriesIds;
  final List<ActivityEventType> eventTypes;
  final List<ActivityEventType> eventTypesNot;
  final List<String> notContentRatings;

  const ActivityQuery({
    this.window,
    this.seriesIds = const [],
    this.eventTypes = const [],
    this.eventTypesNot = const [],
    this.notContentRatings = const [],
  });

  /// A deny-list sends nothing when every rating is allowed: series filters hide removals.
  factory ActivityQuery.forPreferences({ActivityWindow? window}) =>
      ActivityQuery(
        window: window,
        notContentRatings: ContentRatingFilter.excludedByPreference(),
      );

  Map<String, dynamic> toParams() => {
    if (window != null) 'window': window!.apiValue,
    if (seriesIds.isNotEmpty) 'series_id': seriesIds,
    if (eventTypes.isNotEmpty)
      'event_type': [for (final t in eventTypes) t.apiValue],
    if (eventTypesNot.isNotEmpty)
      'event_type_not': [for (final t in eventTypesNot) t.apiValue],
    if (notContentRatings.isNotEmpty) 'not_content_rating': notContentRatings,
  };
}
