import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/models/upcoming_series.dart';

/// The volumes one day brings; they share a single notification.
class ReleaseReminder {
  final DateTime day;
  final List<ReminderVolume> volumes;

  const ReleaseReminder({required this.day, required this.volumes});

  static const int hour = 9;

  DateTime get at => DateTime(day.year, day.month, day.day, hour);

  int get id => day.year * 10000 + day.month * 100 + day.day;

  static DateTime dayOfId(int id) =>
      DateTime(id ~/ 10000, id ~/ 100 % 100, id % 100);

  /// The same releases in the shape the release rows take.
  UpcomingData toUpcoming() => UpcomingData(
    works: [for (final v in volumes) ...v.release.works],
    series: {for (final v in volumes) v.series.id: v.series},
  );
}

class ReminderVolume {
  final UpcomingRelease release;
  final UpcomingSeries series;

  /// Set for a rating whose covers the user has blurred.
  final bool hideTitle;

  const ReminderVolume({
    required this.release,
    required this.series,
    this.hideTitle = false,
  });

  String get title {
    final own = release.work.seriesTitle ?? '';
    return own.isNotEmpty ? own : series.title;
  }
}
