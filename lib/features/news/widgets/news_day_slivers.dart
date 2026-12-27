import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/news/controllers/news_feed_controller.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/widgets/news_columns_sliver.dart';

/// Each day's heading with its articles in [columns] under it. Release lists come one a day, with
/// covers enough to fill the whole width.
List<Widget> newsDaySlivers({
  required List<NewsDay> days,
  required int columns,
  required double gap,
  required Widget Function(News news, int index) cardBuilder,
}) {
  final slivers = <Widget>[];
  var before = 0;
  for (final (day: date, :items) in days) {
    final first = before;
    before += items.length;
    slivers
      ..add(
        SliverToBoxAdapter(
          key: ValueKey('news_day_$date'),
          child: date == null
              ? const SizedBox(height: 12)
              : NewsDayHeading(day: date),
        ),
      )
      ..add(
        NewsColumnsSliver(
          key: ValueKey('news_of_$date'),
          itemCount: items.length,
          columns: items.every((n) => n.kind == NewsKind.releases)
              ? 1
              : columns,
          gap: gap,
          itemBuilder: (context, i) => Padding(
            key: ValueKey('news_${items[i].id}'),
            padding: EdgeInsets.only(bottom: gap),
            child: cardBuilder(items[i], first + i),
          ),
        ),
      );
  }
  return slivers;
}

class NewsDayHeading extends StatelessWidget {
  final DateTime day;

  const NewsDayHeading({super.key, required this.day});

  // Only intl's built-in English symbols are loaded; no initializeDateFormatting runs.
  static const String _locale = 'en_US';

  static const double fontSize = 19;
  static const EdgeInsets padding = EdgeInsets.only(top: 12, bottom: 10);

  static int _daysAgo(DateTime day) {
    final now = DateTime.now();
    return DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
  }

  static String labelOf(DateTime day) => switch (_daysAgo(day)) {
    0 => LocalizationService().translate('upcoming_today'),
    1 => LocalizationService().translate('news_yesterday'),
    _ => DateFormat(
      day.year == DateTime.now().year ? 'EEEE d MMMM' : 'EEEE d MMMM y',
      _locale,
    ).format(day),
  };

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Text(
      labelOf(day).toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.display(
        color: _daysAgo(day) == 0 ? context.colors.accent : context.colors.text,
        fontSize: fontSize,
        height: 1.2,
      ),
    ),
  );
}
