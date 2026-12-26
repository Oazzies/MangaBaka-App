import 'package:mangabaka_app/features/series/models/series_work.dart';

/// One volume on one day. The API lists its paperback and its digital edition as separate works.
class UpcomingRelease {
  /// Print before digital; never empty.
  final List<SeriesWork> works;

  const UpcomingRelease(this.works);

  SeriesWork get work => works.first;

  List<String> get formats => {
    for (final w in works)
      if (w.medium.isNotEmpty) w.medium,
  }.toList();

  static List<UpcomingRelease> merge(Iterable<SeriesWork> works) {
    final groups = <Object, List<SeriesWork>>{};
    for (final w in works) {
      final key = w.seriesId == null
          ? w.id
          : (w.seriesId, w.sequenceString, w.releaseDate, w.edition);
      groups.putIfAbsent(key, () => []).add(w);
    }
    return [
      for (final group in groups.values)
        UpcomingRelease([
          ...group.where((w) => w.medium != digital),
          ...group.where((w) => w.medium == digital),
        ]),
    ];
  }

  static const String digital = 'digital';
}
