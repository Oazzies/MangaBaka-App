import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/entry_comparison.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';

/// The server fills an empty start or finish date with today when an entry gets a status. Nobody
/// started or finished reading today, so this takes those out again.
class FilledDates {
  FilledDates(this._read, this._writer);

  static const _fields = [EntryField.startDate, EntryField.finishDate];

  final Future<AccountSnapshot> Function() _read;
  final AccountWriter _writer;

  /// The dates [now] got today on top of everything that was [wanted].
  static List<EntryField> on(AccountEntry? now, EntryValues wanted) => [
    if (now != null && EntryComparison.holds(now.values, wanted))
      for (final field in _fields)
        if (now.values[field] case final String date
            when wanted[field] == null &&
                EntryComparison.isFilledAt(date, DateTime.now()))
          field,
  ];

  /// The account as it is then, and what went wrong. [wanted] is what each series should hold.
  /// Throws when the account can't be read again.
  Future<(AccountSnapshot, Object?)> clear(
    AccountSnapshot account,
    Map<int, EntryValues> wanted,
  ) async {
    final requests = [
      for (final MapEntry(key: id, value: values) in wanted.entries)
        if (on(account[id], values) case final filled when filled.isNotEmpty)
          {'series_id': id, for (final field in filled) field.apiName: null},
    ];
    if (requests.isEmpty) return (account, null);
    final (_, error) = await _writer.run(requests, insertOnly: false);
    return (await _read(), error);
  }
}
