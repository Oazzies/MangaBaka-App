import 'package:intl/intl.dart';

class AppDateUtils {
  AppDateUtils._();

  // Only intl's built-in English symbols are loaded; no initializeDateFormatting runs.
  static const String _locale = 'en_US';

  static String extractYear(String date) {
    if (date.isEmpty) return '';
    return date.length >= 4 ? date.substring(0, 4) : date;
  }

  static String formatFullDate(String date) {
    if (date.isEmpty) return '';
    try {
      final dt = DateTime.parse(date);
      return DateFormat('MMM d, yyyy').format(dt);
    } on FormatException {
      return date;
    }
  }

  static String formatDay(DateTime date, {bool withYear = true}) =>
      DateFormat(withYear ? 'MMM d, yyyy' : 'MMM d', _locale).format(date);

  static String formatMonth(DateTime date) =>
      DateFormat('MMMM yyyy', _locale).format(date);

  static String formatShortMonth(DateTime date) =>
      DateFormat('MMM', _locale).format(date);

  static String formatTime(DateTime date, {bool use24h = false}) =>
      DateFormat(use24h ? 'HH:mm' : 'h:mm a', _locale).format(date);
}
