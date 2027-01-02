import 'package:mangabaka_app/features/library/models/library_entry.dart';

enum ReadingPriority {
  low(10),
  medium(20),
  high(30);

  const ReadingPriority(this.value);

  final int value;

  /// What the server gives an entry nobody set a priority on.
  static const int defaultValue = 20;

  /// The API takes any number from 10 to 30; the website calls only 30 high.
  static ReadingPriority of(int value) => switch (value) {
    < 20 => low,
    < 30 => medium,
    _ => high,
  };

  static int parse(Object? raw) => switch (LibraryEntry.asInt(raw)) {
    final int value when value >= 10 && value <= 30 => value,
    _ => defaultValue,
  };

  String get labelKey => 'priority_$name';
}
