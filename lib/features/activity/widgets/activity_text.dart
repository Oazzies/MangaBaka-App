import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/utils/date_utils.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';

abstract final class ActivityText {
  static List<String> changes(
    ActivitySeriesCard card,
    LocalizationService l10n, {
    bool clearedProgress = false,
  }) {
    String fill(String key, Map<String, String> values) {
      var text = l10n.translate(key);
      values.forEach((k, v) => text = text.replaceAll('{$k}', v));
      return text;
    }

    final out = <String>[];
    final state = card.state;
    if (state != null && state.from != state.to) {
      if (state.to == null) {
        out.add(l10n.translate('activity_removed'));
      } else if (state.from == null) {
        out.add(
          fill('activity_added_as', {'state': l10n.translate(state.to!)}),
        );
      } else {
        out.add(
          fill('activity_state_change', {
            'from': l10n.translate(state.from!),
            'to': l10n.translate(state.to!),
          }),
        );
      }
    }
    for (final (change, many, one) in [
      (card.chapter, 'activity_chapters', 'activity_chapter'),
      (card.volume, 'activity_volumes', 'activity_volume'),
    ]) {
      if (change == null) continue;
      final from = change.from;
      // The API stores 0 as nothing; a removal clears everything, which needs no line of its own.
      final cleared =
          clearedProgress && from != null && (state == null || state.to != null);
      final to = change.to ?? (cleared ? 0 : null);
      if (to == null || from == to) continue;
      out.add(
        from == null
            ? fill(one, {'to': number(to)})
            : fill(many, {'from': number(from), 'to': number(to)}),
      );
    }
    final rating = card.rating;
    if (rating != null && rating.from != rating.to) {
      final to = rating.to;
      final from = rating.from;
      if (to == null) {
        out.add(l10n.translate('activity_rating_cleared'));
      } else if (from == null) {
        out.add(fill('activity_rated', {'to': number(to)}));
      } else {
        out.add(
          fill('activity_rated_was', {'to': number(to), 'from': number(from)}),
        );
      }
    }
    return out;
  }

  static String bulk(ActivityBulkCard card, LocalizationService l10n) => l10n
      .translate('activity_bulk_${card.action.name}')
      .replaceAll('{n}', '${card.seriesCount}');

  static String updates(int count, LocalizationService l10n) => l10n
      .translate(count == 1 ? 'activity_updates_one' : 'activity_updates')
      .replaceAll('{n}', '$count');

  static String number(num value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  /// The session from its first to its last update, as short as the two allow.
  static String range(
    BuildContext context,
    DateTime? startedAt,
    DateTime? endedAt, {
    DateTime? now,
  }) {
    final end = (endedAt ?? startedAt)?.toLocal();
    final start = (startedAt ?? endedAt)?.toLocal();
    if (start == null || end == null) return '';
    final l10n = LocalizationService();
    final today = now ?? DateTime.now();
    if (end.difference(start).inMinutes < 1) {
      return _dayTime(context, end, today, l10n);
    }
    final between = l10n.translate('activity_range');
    if (_sameDay(start, end)) {
      return between
          .replaceAll('{start}', _dayTime(context, start, today, l10n))
          .replaceAll('{end}', _time(context, end));
    }
    return between
        .replaceAll('{start}', _day(start, today))
        .replaceAll('{end}', _day(end, today));
  }

  /// When the session ended: the time today, the day otherwise.
  static String when(BuildContext context, DateTime? endedAt, {DateTime? now}) {
    final end = endedAt?.toLocal();
    if (end == null) return '';
    final today = now ?? DateTime.now();
    return _sameDay(end, today) ? _time(context, end) : _day(end, today);
  }

  static String _dayTime(
    BuildContext context,
    DateTime d,
    DateTime today,
    LocalizationService l10n,
  ) => l10n
      .translate('activity_day_time')
      .replaceAll('{day}', _day(d, today))
      .replaceAll('{time}', _time(context, d));

  static String _day(DateTime d, DateTime today) =>
      AppDateUtils.formatDay(d, withYear: d.year != today.year);

  static String _time(BuildContext context, DateTime d) =>
      AppDateUtils.formatTime(
        d,
        use24h: MediaQuery.alwaysUse24HourFormatOf(context),
      );

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
