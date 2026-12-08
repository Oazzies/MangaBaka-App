import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/controllers/library_order_freeze.dart';
import 'package:mangabaka_app/features/library/helpers/library_filter_helper.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';

/// Hands back the same [LibraryFilterHelper] until an input changes, so the library is filtered
/// and sorted once per change instead of once per rebuild and per reader.
class LibraryFilterCache {
  LibraryFilterHelper? _helper;
  List<Object?> _key = const [];

  LibraryFilterHelper helperFor({
    required List<LibraryEntry> entries,
    required String query,
    required SearchFilters? filters,
    required List<String> contentPreferences,
    required String? defaultSortBy,
    LibraryOrderFreeze? frozenOrder,
    Object? orderScope,
  }) {
    final key = [
      query,
      filters,
      defaultSortBy,
      orderScope,
      frozenOrder,
      frozenOrder?.revision,
    ];
    final helper = _helper;
    if (helper != null &&
        _sameEntries(helper.allEntries, entries) &&
        listEquals(helper.contentPreferences, contentPreferences) &&
        listEquals(_key, key)) {
      return helper;
    }
    _key = key;
    return _helper = LibraryFilterHelper(
      allEntries: entries,
      query: query,
      filters: filters,
      contentPreferences: contentPreferences,
      defaultSortBy: defaultSortBy,
      frozenOrder: frozenOrder,
      orderScope: orderScope,
    );
  }

  /// A list scope builds a fresh list each time, so the rows are compared, not the list.
  static bool _sameEntries(List<LibraryEntry> a, List<LibraryEntry> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }
}
