import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/utils/date_utils.dart';
import 'package:mangabaka_app/features/profile/controllers/reading_history_controller.dart';
import 'package:mangabaka_app/features/profile/models/reading_month.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/statistic_bar_chart.dart';

String readingMetricLabel(ReadingMetric metric) =>
    LocalizationService().translate(switch (metric) {
      ReadingMetric.chapters => 'chapters',
      ReadingMetric.volumes => 'volumes',
    });

class ReadingMonthBars extends StatefulWidget {
  /// At least one.
  final List<ReadingMonth> months;
  final ReadingMetric metric;

  /// Opens on the month with the most, or else on the newest.
  final bool busiestFirst;
  final Widget? trailing;

  const ReadingMonthBars({
    super.key,
    required this.months,
    required this.metric,
    this.busiestFirst = false,
    this.trailing,
  });

  @override
  State<ReadingMonthBars> createState() => _ReadingMonthBarsState();
}

class _ReadingMonthBarsState extends State<ReadingMonthBars> {
  DateTime? _picked;

  num _amount(ReadingMonth month) => switch (widget.metric) {
    ReadingMetric.chapters => month.chapters,
    ReadingMetric.volumes => month.volumes,
  };

  int get _first {
    final months = widget.months;
    if (!widget.busiestFirst) return months.length - 1;
    var busiest = 0;
    for (var i = 1; i < months.length; i++) {
      if (_amount(months[i]) > _amount(months[busiest])) busiest = i;
    }
    return busiest;
  }

  @override
  Widget build(BuildContext context) {
    final months = widget.months;
    final unit = readingMetricLabel(widget.metric);
    final picked = months.indexWhere((m) => m.month == _picked);
    return StatisticBarChart(
      bars: [
        for (final m in months)
          (
            value: _amount(m),
            axis: AppDateUtils.formatShortMonth(m.month),
            semantics:
                '${AppDateUtils.formatMonth(m.month)}, '
                '${_amount(m).round()} $unit',
          ),
      ],
      picked: picked < 0 ? _first : picked,
      onPicked: (i) => setState(() => _picked = months[i].month),
      header: (i) => StatisticChartHeader(
        value: '${_amount(months[i]).round()}',
        label: AppDateUtils.formatMonth(months[i].month),
        trailing: widget.trailing,
      ),
    );
  }
}
