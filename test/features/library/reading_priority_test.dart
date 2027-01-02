import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/reading_priority.dart';

void main() {
  LibraryEntry entry(Object? priority, {String state = 'plan_to_read'}) =>
      LibraryEntry.fromJson({
        'id': 1,
        'state': state,
        'priority': priority,
        'series': {'id': 42, 'title': 'Series 42'},
      });

  test('a number between two levels is named as the website names it', () {
    for (final (value, level) in const [
      (10, ReadingPriority.low),
      (19, ReadingPriority.low),
      (20, ReadingPriority.medium),
      (29, ReadingPriority.medium),
      (30, ReadingPriority.high),
    ]) {
      expect(ReadingPriority.of(value), level, reason: '$value');
    }
  });

  test('a priority the API would not send counts as never set', () {
    for (final raw in const [null, 'high', 0, 9, 31]) {
      expect(entry(raw).priority, ReadingPriority.defaultValue);
    }
    expect(entry('30').priority, 30);
  });

  test('only a planned series has a priority to show', () {
    expect(entry(30).plannedPriority, ReadingPriority.high);
    expect(entry(30, state: 'reading').plannedPriority, isNull);
    expect(entry(30, state: 'considering').plannedPriority, isNull);
  });
}
