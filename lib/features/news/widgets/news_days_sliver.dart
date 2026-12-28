import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/news/controllers/news_feed_controller.dart';
import 'package:mangabaka_app/features/news/models/news.dart';

/// Each day's heading with its articles in [columns] under it. A day is built whole: a list per day
/// would keep a card of every day alive, however far away. Needs a key per filter, or the list keeps
/// its place in the days of the last one.
class NewsDaysSliver extends StatelessWidget {
  final List<NewsDay> days;
  final int columns;
  final double gap;
  final Widget Function(News news, int index) cardBuilder;

  const NewsDaysSliver({
    super.key,
    required this.days,
    required this.columns,
    required this.gap,
    required this.cardBuilder,
  });

  @override
  Widget build(BuildContext context) {
    var count = 0;
    final firsts = [
      for (final (day: _, :items) in days)
        (count += items.length) - items.length,
    ];
    return SliverList.builder(
      itemCount: days.length,
      findChildIndexCallback: (key) {
        final i = days.indexWhere((d) => ValueKey(d.day) == key);
        return i < 0 ? null : i;
      },
      itemBuilder: (context, i) => _day(days[i], firsts[i]),
    );
  }

  Widget _day(NewsDay day, int first) {
    final (day: date, :items) = day;
    // Release lists come one a day, with covers enough to fill the whole width.
    final across = items.every((n) => n.kind == NewsKind.releases)
        ? 1
        : columns;
    return Column(
      key: ValueKey(date),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (date == null)
          const SizedBox(height: 12)
        else
          NewsDayHeading(day: date),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var c = 0; c < across; c++) ...[
              if (c > 0) SizedBox(width: gap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = c; i < items.length; i += across)
                      Padding(
                        key: ValueKey(items[i].id),
                        padding: EdgeInsets.only(bottom: gap),
                        child: RepaintBoundary(
                          child: cardBuilder(items[i], first + i),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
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
