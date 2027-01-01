import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';

import '../../transfer/support/fake_account.dart';

Series catalogSeries(int id, {String state = 'active', int? into}) =>
    Series.fromJson({
      'id': id,
      'title': 'Series $id',
      'state': state,
      'merged_with': into,
    });

AccountEntry accountEntry(int id, Map<String, Object?> values) =>
    AccountEntry.fromJson({
      'series_id': id,
      'state': 'reading',
      'is_private': false,
      'priority': 20,
      'list_ids': const <int>[],
      ...values,
    });

/// The item for [old], merged into [into] or removed, as [account] holds it now.
Future<ReviewItem> reviewItem(FakeAccount account, int old, {int? into}) async {
  final now = await account.reader.read();
  return ReviewItem(
    series: catalogSeries(
      old,
      state: into == null ? 'deleted' : 'merged',
      into: into,
    ),
    entry: now[old]!,
    target: into == null ? null : catalogSeries(into),
    current: now[into],
  );
}

/// A catalog that answers like `series/batch` plus the single lookups.
class FakeCatalog {
  FakeCatalog(Iterable<Series> series)
    : series = {for (final s in series) s.id: s};

  final Map<String, Series> series;
  final Set<String> failing = {};
  final List<List<String>> asked = [];
  bool isOffline = false;

  Future<SeriesLookup> lookUp(List<String> ids) async {
    asked.add(ids);
    if (isOffline) {
      throw NetworkException(message: 'offline', code: 'NETWORK_ERROR');
    }
    return SeriesLookup(
      [
        for (final id in ids)
          if (!failing.contains(id)) ?series[id],
      ],
      failed: {...ids.where(failing.contains)},
    );
  }
}
