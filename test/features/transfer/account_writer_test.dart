import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/transfer/services/account_writer.dart';

import 'support/fake_account.dart';

void main() {
  late FakeAccount account;
  late AccountWriter writer;
  final pauses = <Duration>[];

  setUp(() {
    account = FakeAccount();
    pauses.clear();
    writer = AccountWriter(account.batch, pause: (d) async => pauses.add(d));
  });

  List<Map<String, Object?>> entries(int count) => [
    for (var id = 1; id <= count; id++) {'series_id': id, 'state': 'reading'},
  ];

  test('sends a hundred at a time and counts along', () async {
    final sent = <int>[];
    final result = await writer.run(
      entries(250),
      insertOnly: true,
      onSent: sent.add,
    );
    expect(result, (250, null));
    expect([for (final b in account.batches) b.length], [100, 100, 50]);
    expect(sent, [100, 200, 250]);
    expect(account.entries, hasLength(250));
  });

  test('one refused series does not take the rest down', () async {
    account.refused.addAll({7, 63});
    final result = await writer.run(entries(100), insertOnly: true);
    expect(result, (100, null));
    expect(account.entries, hasLength(98));
    expect(account.entries.keys, isNot(contains(7)));
  });

  test('waits out a passing failure', () async {
    account.batchErrors.addAll([
      NetworkException(message: 'gone'),
      ApiException(message: 'busy', statusCode: 503),
    ]);
    expect(await writer.run(entries(3), insertOnly: true), (3, null));
    expect(pauses, const [Duration(seconds: 2), Duration(seconds: 4)]);
    expect(account.entries, hasLength(3));
  });

  test('stops when the failure stays, and says where', () async {
    final signedOut = ApiException(message: 'signed out', statusCode: 401);
    final slow = List.filled(3, NetworkException(message: 'gone'));
    await writer.run(entries(100), insertOnly: true);
    account.batchErrors.addAll([...slow]);
    final (sent, error) = await writer.run(entries(150), insertOnly: true);
    expect(sent, 0);
    expect(error, isA<NetworkException>());

    account.batchErrors.add(signedOut);
    expect(await writer.run(entries(150), insertOnly: true), (0, signedOut));
  });
}
