import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';

void main() {
  test('only the newest ticket is current', () {
    final latest = LatestRequest();
    final first = latest.begin();
    final second = latest.begin();
    expect(latest.isCurrent(first), isFalse);
    expect(latest.isCurrent(second), isTrue);
  });

  test('invalidate makes every earlier ticket stale', () {
    final latest = LatestRequest();
    final ticket = latest.begin();
    latest.invalidate();
    expect(latest.isCurrent(ticket), isFalse);
  });
}
