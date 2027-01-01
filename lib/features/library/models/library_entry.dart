import 'package:mangabaka_app/features/library/models/reading_priority.dart';
import 'package:mangabaka_app/features/library/services/state_normalizer.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

class LibraryEntry {
  final String id;
  final String state;
  final String? note;
  final int? progressChapter;
  final int? progressVolume;
  final int? numberOfRereads;
  final int? rating;
  final int priority;
  final DateTime? updatedAt;
  final DateTime? createdAt;
  final Series series;

  LibraryEntry({
    required this.id,
    required this.state,
    this.note,
    this.progressChapter,
    this.progressVolume,
    this.numberOfRereads,
    this.rating,
    this.priority = ReadingPriority.defaultValue,
    this.updatedAt,
    this.createdAt,
    required this.series,
  });

  factory LibraryEntry.fromJson(Map<String, dynamic> json) {
    final rawSeries = json['Series'] ?? json['series'];
    if (rawSeries is! Map) {
      throw FormatException('Library entry missing Series payload');
    }

    // The id is the local primary key; a throw makes the sync skip it and not prune a partial list.
    final id = json['id']?.toString() ?? '';
    if (id.isEmpty) {
      throw FormatException('Library entry has no id');
    }
    final series = Series.fromJson(rawSeries.cast<String, dynamic>());
    if (series.id.isEmpty) {
      throw FormatException('Library entry series has no id');
    }

    return LibraryEntry(
      id: id,
      state: json['state']?.toString() ?? '',
      note: json['note']?.toString(),
      progressChapter: asInt(json['progress_chapter']),
      progressVolume: asInt(json['progress_volume']),
      numberOfRereads: asInt(json['number_of_rereads']),
      rating: asInt(json['rating']),
      priority: ReadingPriority.parse(json['priority']),
      updatedAt: _asDate(json['updated_at']),
      createdAt: _asDate(json['created_at']),
      series: series,
    );
  }

  /// Null unless the series is planned: the account keeps a priority beyond that, but it then
  /// says nothing about what to read next.
  late final ReadingPriority? plannedPriority =
      StateNormalizer.normalize(state) == 'plan_to_read'
      ? ReadingPriority.of(priority)
      : null;

  /// Lenient: a throw drops the entry, and a full import would then prune it as if deleted.
  static int? asInt(Object? raw) => switch (raw) {
    final num n => n.toInt(),
    final String s => num.tryParse(s)?.toInt(),
    _ => null,
  };

  static DateTime? _asDate(Object? raw) =>
      raw is String ? DateTime.tryParse(raw) : null;
}
