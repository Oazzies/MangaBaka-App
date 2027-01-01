import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';
import 'package:mangabaka_app/features/transfer/services/filled_dates.dart';

import 'support/fake_account.dart';

void main() {
  final today = DateTime.now().toIso8601String().substring(0, 10);
  late FakeAccount account;
  late FilledDates dates;

  setUp(() {
    account = FakeAccount(
      entries: {
        1: {'progress_chapter': 5, 'start_date': today},
        2: {'start_date': '2024-03-01', 'finish_date': today},
      },
    );
    dates = FilledDates(
      () => account.reader.read(),
      AccountWriter(account.batch, pause: (_) async {}),
    );
  });

  EntryValues wanted(Map<String, Object?> values) =>
      EntryValues.fromApi({'state': 'reading', ...values});

  test('takes out only what nobody wanted', () async {
    final (after, error) = await dates.clear(await account.reader.read(), {
      1: wanted({'progress_chapter': 5}),
      2: wanted({'start_date': '2024-03-01'}),
    });
    expect(error, isNull);
    expect(after[1]!.values.startDate, isNull);
    expect(after[2]!.values.startDate, '2024-03-01');
    expect(after[2]!.values.finishDate, isNull);
  });

  test('leaves an entry alone that does not hold the rest', () async {
    await dates.clear(await account.reader.read(), {
      1: wanted({'progress_chapter': 9}),
    });
    expect(account.batches, isEmpty);
    expect(account.entries[1]!['start_date'], today);
  });

  test('leaves a date alone that the server cannot have filled in', () async {
    await dates.clear(await account.reader.read(), {
      2: wanted({'finish_date': today}),
    });
    expect(account.batches, isEmpty);
  });

  test('sends nothing when there is nothing to take out', () async {
    final now = await account.reader.read();
    final (after, _) = await dates.clear(now, {
      1: wanted({'start_date': today}),
      7: wanted({}),
    });
    expect(after, same(now));
    expect(account.batches, isEmpty);
  });
}
