import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

class ActivityChange<T> {
  final T? from;
  final T? to;

  const ActivityChange({this.from, this.to});

  static ActivityChange<T>? parse<T>(Object? raw) {
    if (raw is! Map) return null;
    final from = raw['from'];
    final to = raw['to'];
    return ActivityChange<T>(
      from: from is T ? from : null,
      to: to is T ? to : null,
    );
  }
}

enum ActivityBulkAction {
  added,
  updated,
  removed;

  static ActivityBulkAction? parse(Object? raw) {
    for (final action in values) {
      if (action.name == raw) return action;
    }
    return null;
  }
}

/// Cards are beta upstream: a kind or bulk action this app does not know is skipped, not shown.
sealed class ActivityCard {
  final String id;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final int updateCount;

  const ActivityCard({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.updateCount,
  });

  static ActivityCard? tryParse(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final startedAt = _date(json['started_at']);
    final endedAt = _date(json['ended_at']);
    final updateCount = _int(json['update_count']) ?? 0;
    switch (json['kind']) {
      case 'series':
        final series = json['series'];
        if (series is! Map) return null;
        final progress = json['progress'];
        return ActivitySeriesCard(
          id: id,
          startedAt: startedAt,
          endedAt: endedAt,
          updateCount: updateCount,
          series: Series.fromJson(series.cast<String, dynamic>()),
          state: ActivityChange.parse<String>(json['state']),
          rating: ActivityChange.parse<num>(json['rating']),
          chapter: progress is Map
              ? ActivityChange.parse<num>(progress['chapter'])
              : null,
          volume: progress is Map
              ? ActivityChange.parse<num>(progress['volume'])
              : null,
          isPrivate: json['is_private'] is bool
              ? json['is_private'] as bool
              : null,
        );
      case 'bulk':
        final action = ActivityBulkAction.parse(json['action']);
        if (action == null) return null;
        return ActivityBulkCard(
          id: id,
          startedAt: startedAt,
          endedAt: endedAt,
          updateCount: updateCount,
          action: action,
          seriesCount: _int(json['series_count']) ?? updateCount,
        );
    }
    return null;
  }

  /// Reads a feed page's `data` or an `activity_feed` block's `data.cards`.
  static List<ActivityCard> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final out = <ActivityCard>[];
    for (final item in raw) {
      if (item is! Map) continue;
      try {
        final card = tryParse(item.cast<String, dynamic>());
        if (card != null) out.add(card);
      } catch (e, st) {
        LoggingService.logger.warning(
          'Skipping malformed activity card',
          e,
          st,
        );
      }
    }
    return out;
  }

  static DateTime? _date(Object? raw) =>
      raw is String ? DateTime.tryParse(raw) : null;

  static int? _int(Object? raw) => raw is num ? raw.toInt() : null;
}

class ActivitySeriesCard extends ActivityCard {
  final Series series;
  final ActivityChange<String>? state;
  final ActivityChange<num>? rating;
  final ActivityChange<num>? chapter;
  final ActivityChange<num>? volume;

  /// Only the owner's feed sends it.
  final bool? isPrivate;

  const ActivitySeriesCard({
    required super.id,
    required super.startedAt,
    required super.endedAt,
    required super.updateCount,
    required this.series,
    this.state,
    this.rating,
    this.chapter,
    this.volume,
    this.isPrivate,
  });
}

class ActivityBulkCard extends ActivityCard {
  final ActivityBulkAction action;
  final int seriesCount;

  const ActivityBulkCard({
    required super.id,
    required super.startedAt,
    required super.endedAt,
    required super.updateCount,
    required this.action,
    required this.seriesCount,
  });
}

class ActivityPage {
  final List<ActivityCard> cards;
  final String? cursor;
  final bool hasMore;

  const ActivityPage({
    required this.cards,
    required this.cursor,
    required this.hasMore,
  });

  factory ActivityPage.fromJson(Object? json) {
    final map = json is Map ? json : const {};
    final pagination = map['pagination'];
    final cursor = pagination is Map ? pagination['cursor'] : null;
    final more = pagination is Map && pagination['more'] == true;
    return ActivityPage(
      cards: ActivityCard.listFrom(map['data']),
      cursor: cursor is String && cursor.isNotEmpty ? cursor : null,
      hasMore: more && cursor is String && cursor.isNotEmpty,
    );
  }
}
