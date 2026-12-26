import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';

void main() {
  test('nothing recorded has one form: 0, blank and null are all absent', () {
    final values = EntryValues.fromApi(const {
      'state': 'reading',
      'progress_chapter': 0,
      'progress_volume': null,
      'rating': 0,
      'number_of_rereads': 0,
      'note': '  ',
      'start_date': null,
    });
    expect(values.fields, [EntryField.state]);
    expect(values, EntryValues.fromApi(const {'state': 'reading'}));
  });

  test('both date forms of the API are the same day', () {
    expect(
      EntryValues.fromApi(const {'start_date': '2024-02-29T00:00:00.000Z'}),
      EntryValues.fromApi(const {'start_date': '2024-02-29'}),
    );
  });

  test('a value the API would refuse is dropped instead of sent', () {
    final values = EntryValues.fromApi(const {
      'state': 'lost',
      'progress_chapter': 10001,
      'progress_volume': -3,
      'rating': 101,
      'number_of_rereads': 1001,
      'start_date': '2023-02-30',
      'finish_date': '0000-00-00',
      'read_link': 'javascript:alert(1)',
      'priority': 5,
      'is_private': 'yes',
    });
    expect(values.isEmpty, isTrue);
  });

  test('a half chapter survives and a whole one is a whole number', () {
    expect(EntryValues.fromApi(const {'progress_chapter': 12.5}).chapter, 12.5);
    expect(EntryValues.fromApi(const {'progress_chapter': '41.0'}).chapter, 41);
  });

  test('a named field that holds nothing is sent as a clear', () {
    final values = EntryValues.fromApi(const {'state': 'reading'});
    expect(values.toApi(), {'state': 'reading'});
    expect(
      values.toApi(
        only: [EntryField.rating, EntryField.isPrivate, EntryField.priority],
      ),
      {'rating': null, 'is_private': false, 'priority': 20},
    );
  });

  test('leaves out what an entry has without being told', () {
    final plain = EntryValues({
      EntryField.chapter: 3,
      EntryField.isPrivate: false,
      EntryField.priority: EntryValues.defaultPriority,
    });
    expect(plain.toldFields, [EntryField.chapter]);

    final told = EntryValues({
      EntryField.isPrivate: true,
      EntryField.priority: 10,
    });
    expect(told.toldFields, [EntryField.isPrivate, EntryField.priority]);
  });
}
