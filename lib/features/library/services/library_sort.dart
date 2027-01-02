import 'dart:math';

import 'package:mangabaka_app/features/library/models/library_entry.dart';

abstract final class LibrarySort {
  /// One seed per run: a rebuild keeps the random order instead of reshuffling under the user.
  static final int _randomSeed = Random().nextInt(1 << 31);

  static void apply(List<LibraryEntry> entries, String sortBy) {
    if (sortBy == 'random') {
      entries.sort((a, b) => a.series.id.compareTo(b.series.id));
      entries.shuffle(Random(_randomSeed));
      return;
    }
    entries.sort((a, b) => _compare(a, b, sortBy));
  }

  static int _compare(LibraryEntry a, LibraryEntry b, String sortBy) {
    switch (sortBy) {
      case 'name_asc':
        return _byTitle(a, b);
      case 'name_desc':
        return _byTitle(b, a);
      case 'my_score_desc':
        return _byUserScore(a, b, descending: true);
      case 'my_score_asc':
        return _byUserScore(a, b, descending: false);
      case 'priority_desc':
        return _byPriority(a, b, descending: true);
      case 'priority_asc':
        return _byPriority(a, b, descending: false);
      case 'popularity_desc':
      case 'rating_desc':
      case 'score_desc':
        return _rating(b).compareTo(_rating(a));
      case 'popularity_asc':
      case 'rating_asc':
      case 'score_asc':
        return _rating(a).compareTo(_rating(b));
      case 'last_updated':
        return b.series.lastUpdated.compareTo(a.series.lastUpdated);
      case 'created_at':
        return _byNewest(a, b, a.createdAt, b.createdAt);
      case 'updated_at':
        return _byNewest(a, b, a.updatedAt, b.updatedAt);
      case 'chapters_desc':
        return _chapters(b).compareTo(_chapters(a));
      case 'chapters_asc':
        return _chapters(a).compareTo(_chapters(b));
      case 'unread_desc':
        return _unread(b).compareTo(_unread(a));
      case 'unread_asc':
        return _unread(a).compareTo(_unread(b));
      case 'published_start_date_desc':
        return _byDate(a, b, 'start_date', descending: true);
      case 'published_start_date_asc':
        return _byDate(a, b, 'start_date', descending: false);
      case 'published_end_date_desc':
        return _byDate(a, b, 'end_date', descending: true);
      case 'published_end_date_asc':
        return _byDate(a, b, 'end_date', descending: false);
      default:
        return 0;
    }
  }

  static int _byTitle(LibraryEntry a, LibraryEntry b) {
    final byLower = a.series.title.toLowerCase().compareTo(
      b.series.title.toLowerCase(),
    );
    return byLower != 0 ? byLower : a.series.title.compareTo(b.series.title);
  }

  static int _byNewest(
    LibraryEntry a,
    LibraryEntry b,
    DateTime? atA,
    DateTime? atB,
  ) {
    if (atA == null && atB == null) return _byTitle(a, b);
    if (atA == null) return 1;
    if (atB == null) return -1;
    final cmp = atB.compareTo(atA);
    return cmp != 0 ? cmp : _byTitle(a, b);
  }

  static double _rating(LibraryEntry e) =>
      double.tryParse(e.series.rating) ?? 0.0;

  static int _chapters(LibraryEntry e) =>
      int.tryParse(e.series.totalChapters) ?? 0;

  static int _unread(LibraryEntry e) => _chapters(e) - (e.progressChapter ?? 0);

  static int _byUserScore(
    LibraryEntry a,
    LibraryEntry b, {
    required bool descending,
  }) {
    final ra = (a.rating != null && a.rating! > 0) ? a.rating! : null;
    final rb = (b.rating != null && b.rating! > 0) ? b.rating! : null;
    if (ra == null && rb == null) return _byTitle(a, b);
    if (ra == null) return 1;
    if (rb == null) return -1;
    final cmp = descending ? rb.compareTo(ra) : ra.compareTo(rb);
    return cmp != 0 ? cmp : _byTitle(a, b);
  }

  /// A series that isn't planned shows no priority, so those follow as in Recently Updated.
  static int _byPriority(
    LibraryEntry a,
    LibraryEntry b, {
    required bool descending,
  }) {
    final pa = a.plannedPriority;
    final pb = b.plannedPriority;
    if (pa == null && pb == null) {
      return _byNewest(a, b, a.updatedAt, b.updatedAt);
    }
    if (pa == null) return 1;
    if (pb == null) return -1;
    final cmp = descending
        ? pb.value.compareTo(pa.value)
        : pa.value.compareTo(pb.value);
    return cmp != 0 ? cmp : _byTitle(a, b);
  }

  static int _byDate(
    LibraryEntry a,
    LibraryEntry b,
    String key, {
    required bool descending,
  }) {
    final da = a.series.published?[key]?.toString() ?? '';
    final db = b.series.published?[key]?.toString() ?? '';
    if (da.isEmpty && db.isEmpty) return _byTitle(a, b);
    if (da.isEmpty) return 1;
    if (db.isEmpty) return -1;
    final cmp = descending ? db.compareTo(da) : da.compareTo(db);
    return cmp != 0 ? cmp : _byTitle(a, b);
  }
}
