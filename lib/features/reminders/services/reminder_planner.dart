import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/models/upcoming_series.dart';
import 'package:mangabaka_app/features/reminders/models/release_reminder.dart';
import 'package:mangabaka_app/features/reminders/models/reminder_rules.dart';
import 'package:mangabaka_app/features/reminders/models/reminder_series.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

abstract final class ReminderPlanner {
  /// Every day from [from] on that brings the library something, the soonest first.
  ///
  /// [works] may hold earlier ones: they keep a volume that was out before from counting as new.
  static List<ReleaseReminder> plan({
    required Iterable<SeriesWork> works,
    required Map<String, ReminderSeries> library,
    required ReminderRules rules,
    required DateTime from,
  }) {
    final first = <Object, DateTime>{};
    final byDay = <DateTime, List<SeriesWork>>{};
    final wanted = [
      for (final w in works)
        if (_isWanted(library['${w.seriesId}'], rules))
          if (UpcomingData.dayOf(w) case final day?) (work: w, day: day),
    ];
    for (final (:work, :day) in wanted) {
      final known = first[_volumeOf(work)];
      if (known == null || day.isBefore(known)) first[_volumeOf(work)] = day;
    }
    final today = DateTime(from.year, from.month, from.day);
    for (final (:work, :day) in wanted) {
      if (day.isBefore(today) || first[_volumeOf(work)] != day) continue;
      byDay.putIfAbsent(day, () => []).add(work);
    }
    return [
      for (final day in byDay.keys.toList()..sort())
        ReleaseReminder(
          day: day,
          volumes: [
            for (final release in UpcomingRelease.merge(byDay[day]!))
              _volume(release, library['${release.work.seriesId}']!, rules),
          ],
        ),
    ];
  }

  static bool _isWanted(ReminderSeries? series, ReminderRules rules) =>
      series != null &&
      rules.isOnFor(series.id, series.state) &&
      rules.isAllowed(series.contentRating);

  static Object _volumeOf(SeriesWork work) => work.sequenceString.isEmpty
      ? work.id
      : (work.seriesId, work.sequenceString, work.edition);

  static ReminderVolume _volume(
    UpcomingRelease release,
    ReminderSeries series,
    ReminderRules rules,
  ) => ReminderVolume(
    release: release,
    series: UpcomingSeries(
      id: series.id,
      title: series.title,
      coverUrl: series.coverUrl,
      contentRating: series.contentRating.toLowerCase(),
    ),
    hideTitle: rules.hidesTitle(series.contentRating),
  );
}
