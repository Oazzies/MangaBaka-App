import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

num? _num(Object? v) => v is num ? v : num.tryParse('${v ?? ''}');

int _int(Object? v) => _num(v)?.toInt() ?? 0;

String? _text(Object? v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

/// `stats_overview` data. Only public entries count; the nullable rates need rated or dated entries.
class ProfileStats {
  final int totalSeries;
  final num chaptersRead;
  final num volumesRead;
  final int totalRereads;
  final double? meanScore;
  final double? scoreStdDev;
  final double? completionRate;
  final double? finishedRate;
  final int libraryAgeDays;
  final int startedEntries;
  final int finishedEntries;

  const ProfileStats({
    this.totalSeries = 0,
    this.chaptersRead = 0,
    this.volumesRead = 0,
    this.totalRereads = 0,
    this.meanScore,
    this.scoreStdDev,
    this.completionRate,
    this.finishedRate,
    this.libraryAgeDays = 0,
    this.startedEntries = 0,
    this.finishedEntries = 0,
  });

  factory ProfileStats.fromJson(Map<String, dynamic> json) => ProfileStats(
    totalSeries: _int(json['total_series']),
    chaptersRead: _num(json['total_chapters_read']) ?? 0,
    volumesRead: _num(json['total_volumes_read']) ?? 0,
    totalRereads: _int(json['total_rereads']),
    meanScore: _num(json['mean_score'])?.toDouble(),
    scoreStdDev: _num(json['score_std_dev'])?.toDouble(),
    completionRate: _num(json['completion_rate'])?.toDouble(),
    finishedRate: _num(json['finished_rate'])?.toDouble(),
    libraryAgeDays: _int(json['library_age_days']),
    startedEntries: _int(json['started_entries']),
    finishedEntries: _int(json['finished_entries']),
  );
}

/// One `activity_heatmap` day; days without updates are left out of the response.
class HeatmapDay {
  final DateTime date;
  final int count;

  const HeatmapDay(this.date, this.count);

  @override
  bool operator ==(Object other) =>
      other is HeatmapDay && other.date == date && other.count == count;

  @override
  int get hashCode => Object.hash(date, count);

  static List<HeatmapDay> listFrom(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final d in raw)
        if (d is Map)
          if (DateTime.tryParse('${d['date']}') case final date?)
            HeatmapDay(
              DateTime(date.year, date.month, date.day),
              _int(d['count']),
            ),
    ];
  }
}

/// A `library_row` entry (`LibraryEntryV2`): the profile owner's entry and its series.
class ProfileLibraryItem {
  final Series series;
  final String? state;
  final int? rating;

  const ProfileLibraryItem({required this.series, this.state, this.rating});

  static List<ProfileLibraryItem> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final out = <ProfileLibraryItem>[];
    for (final item in raw) {
      if (item is! Map || item['series'] is! Map) continue;
      try {
        final entry = item['entry'] is Map ? item['entry'] as Map : const {};
        out.add(
          ProfileLibraryItem(
            series: Series.fromJson(
              (item['series'] as Map).cast<String, dynamic>(),
            ),
            state: _text(entry['state']),
            rating: _num(entry['rating'])?.toInt(),
          ),
        );
      } catch (e, st) {
        LoggingService.logger.warning(
          'Skipping unreadable library row entry',
          e,
          st,
        );
      }
    }
    return out;
  }
}

/// The `stack` block's stack: enough for a heading and the link to the stack itself.
class ProfileStackInfo {
  final int id;
  final String title;
  final String? description;
  final String contentRating;
  final bool isSpoiler;
  final int entryCount;
  final String? canonicalUrl;

  const ProfileStackInfo({
    required this.id,
    required this.title,
    this.description,
    this.contentRating = 'safe',
    this.isSpoiler = false,
    this.entryCount = 0,
    this.canonicalUrl,
  });

  static ProfileStackInfo? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = _num(json['id'])?.toInt();
    if (id == null) return null;
    return ProfileStackInfo(
      id: id,
      title: _text(json['title']) ?? '',
      description: _text(json['description']),
      contentRating: _text(json['content_rating']) ?? 'safe',
      isSpoiler: json['is_spoiler'] == true,
      entryCount: _int(json['entry_count']),
      canonicalUrl: _text(json['canonical_url']),
    );
  }
}
