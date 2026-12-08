import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_filter.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_api.dart';

/// Records every call. [failCall] maps a 0-based call index to what that call throws.
class FakeBulkApi extends Fake implements LibraryBulkApi {
  final List<List<int>> idCalls = [];
  final List<(LibraryBulkFilter, int, FilterableBulkChange)> filterCalls = [];
  final List<LibraryBulkChange> changes = [];
  final List<LibraryBulkFilter> summaries = [];
  final Map<int, Object> failCall = {};
  int matched = 0;
  Map<int, int> lists = const {};
  Object? summaryError;
  int _calls = 0;

  void _maybeFail() {
    final error = failCall[_calls++];
    if (error != null) throw error;
  }

  @override
  Future<LibraryBulkSummary> summary(LibraryBulkFilter filter) async {
    summaries.add(filter);
    if (summaryError != null) throw summaryError!;
    return LibraryBulkSummary(matched: matched, lists: lists);
  }

  @override
  Future<void> sendIds(List<int> seriesIds, LibraryBulkChange change) async {
    idCalls.add(seriesIds);
    changes.add(change);
    _maybeFail();
  }

  @override
  Future<void> sendFilter(
    LibraryBulkFilter filter,
    int expectedCount,
    FilterableBulkChange change,
  ) async {
    filterCalls.add((filter, expectedCount, change));
    changes.add(change);
    _maybeFail();
  }
}

ApiException conflictError() => ApiException(
  message: 'Conflict',
  statusCode: 409,
  code: LibraryBulkApi.libraryChanged,
);
