import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/utils/date_utils.dart';

void main() {
  group('AppDateUtils', () {
    test('extractYear returns first 4 characters', () {
      expect(AppDateUtils.extractYear('2023-10-05'), '2023');
      expect(AppDateUtils.extractYear('2024'), '2024');
    });

    test('extractYear handles empty or short strings', () {
      expect(AppDateUtils.extractYear(''), '');
      expect(AppDateUtils.extractYear('23'), '23');
    });

    test('formatFullDate formats valid date', () {
      expect(AppDateUtils.formatFullDate('2023-10-05'), 'Oct 5, 2023');
    });

    test('formatFullDate handles invalid date', () {
      expect(AppDateUtils.formatFullDate('invalid-date'), 'invalid-date');
    });

    test('formatFullDate handles empty string', () {
      expect(AppDateUtils.formatFullDate(''), '');
    });

    test('formatDay drops the year only when asked', () {
      final d = DateTime(2026, 11, 7, 9, 5);
      expect(AppDateUtils.formatDay(d), 'Nov 7, 2026');
      expect(AppDateUtils.formatDay(d, withYear: false), 'Nov 7');
    });

    test('formatTime follows the 24-hour setting', () {
      final d = DateTime(2026, 11, 7, 17, 5);
      expect(AppDateUtils.formatTime(d), '5:05 PM');
      expect(AppDateUtils.formatTime(d, use24h: true), '17:05');
    });
  });
}
