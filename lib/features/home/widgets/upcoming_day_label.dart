import 'package:intl/intl.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';

/// How a release day reads across Home and the calendar.
abstract final class UpcomingDayLabel {
  // Only intl's built-in English symbols are loaded; no initializeDateFormatting runs.
  static const String _locale = 'en_US';

  static int _daysAway(DateTime day) {
    final now = DateTime.now();
    return DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }

  static bool isToday(DateTime day) => _daysAway(day) == 0;

  /// Today, tomorrow, or the weekday's name.
  static String relative(DateTime day, {bool short = false}) {
    final l10n = LocalizationService();
    return switch (_daysAway(day)) {
      0 => l10n.translate('upcoming_today'),
      1 when !short => l10n.translate('upcoming_tomorrow'),
      _ => DateFormat(short ? 'EEE' : 'EEEE', _locale).format(day),
    };
  }

  static String month(DateTime day) => DateFormat('MMM', _locale).format(day);

  static String date(DateTime day) => DateFormat('d MMM', _locale).format(day);
}
