import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/services/readers/status_words.dart';

void main() {
  test('accepts the spellings other trackers use', () {
    const spellings = {
      'Plan to Read': 'plan_to_read',
      'plan-to-read': 'plan_to_read',
      'PLANNING': 'plan_to_read',
      'On Hold': 'paused',
      'on-hold': 'paused',
      'Dropped': 'dropped',
      'Re-reading': 'rereading',
      'REPEATING': 'rereading',
      'CURRENT': 'reading',
      'Finished': 'completed',
      'considering': 'considering',
    };
    for (final MapEntry(key: word, value: state) in spellings.entries) {
      expect(StatusWords.stateOf(word), state, reason: word);
    }
  });

  test('an unknown word is no status', () {
    expect(StatusWords.stateOf('gibberish'), isNull);
    expect(StatusWords.stateOf(null), isNull);
    expect(StatusWords.stateOf(''), isNull);
  });
}
