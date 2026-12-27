import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/series_match.dart';

/// A review with [conflicts] series on which the library is at chapter 40 and the import at 60.
ImportReview sampleReview({int conflicts = 3}) {
  final library = EntryValues({
    EntryField.state: 'reading',
    EntryField.chapter: 40,
    EntryField.rating: 80,
  });
  final imported = EntryValues({
    EntryField.state: 'completed',
    EntryField.chapter: 60,
    EntryField.rating: 70,
  });
  final review = ImportReview(
    entries: [
      for (var id = 1; id <= conflicts; id++)
        ImportEntry(_title(id), seriesId: id, values: imported),
    ],
    account: AccountSnapshot(
      entries: {
        for (var id = 1; id <= conflicts; id++)
          id: AccountEntry(seriesId: id, values: library, listIds: const {}),
      },
      lists: const {},
    ),
  );
  for (var id = 1; id <= conflicts; id++) {
    review.setMatch(
      id - 1,
      SeriesMatch.found(
        Series.fromJson({'id': id, 'title': _title(id), 'state': 'active'}),
      ),
    );
  }
  return review;
}

String _title(int id) => id == 2
    ? 'A Series With A Title That Goes On For Much Longer Than Any Screen'
    : 'Series $id';

Series series(int id) =>
    Series.fromJson({'id': id, 'title': 'Series $id', 'state': 'active'});

EntryValues values(Map<EntryField, Object?> v) => EntryValues(v);

ImportEntry entry(
  int id, {
  Map<EntryField, Object?> v = const {},
  List<String> lists = const [],
}) => ImportEntry('Series $id', seriesId: id, values: values(v), lists: lists);

AccountSnapshot account(
  Map<int, Map<EntryField, Object?>> entries, {
  Map<int, Set<int>> on = const {},
}) => AccountSnapshot(
  entries: {
    for (final MapEntry(:key, :value) in entries.entries)
      key: AccountEntry(
        seriesId: key,
        values: values(value),
        listIds: on[key] ?? const {},
      ),
  },
  lists: const {7: 'Favourites', 8: 'Winter'},
);

ImportReview review(
  List<ImportEntry> entries, {
  AccountSnapshot library = AccountSnapshot.empty,
  bool match = true,
}) {
  final r = ImportReview(entries: entries, account: library);
  addTearDown(r.dispose);
  if (match) {
    for (final (i, e) in entries.indexed) {
      r.setMatch(i, SeriesMatch.found(series(e.seriesId!)));
    }
  }
  return r;
}
