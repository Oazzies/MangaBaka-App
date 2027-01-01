import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/date_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/profile/controllers/reading_history_controller.dart';
import 'package:mangabaka_app/features/profile/models/reading_month.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/statistic_bar_chart.dart';

typedef ReadingMetricSwitchBuilder =
    Widget Function(ReadingMetric value, ValueChanged<ReadingMetric> onChanged);

/// Keeps its height while loading, empty or failed, so nothing below it moves.
class ReadingPerMonthChart extends StatefulWidget {
  final ReadingHistoryController controller;
  final ReadingMetricSwitchBuilder switchBuilder;

  const ReadingPerMonthChart({
    super.key,
    required this.controller,
    required this.switchBuilder,
  });

  static String metricLabel(ReadingMetric metric) =>
      LocalizationService().translate(switch (metric) {
        ReadingMetric.chapters => 'chapters',
        ReadingMetric.volumes => 'volumes',
      });

  @override
  State<ReadingPerMonthChart> createState() => _ReadingPerMonthChartState();
}

class _ReadingPerMonthChartState extends State<ReadingPerMonthChart> {
  /// Null is the newest month.
  DateTime? _picked;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => _build(context, widget.controller),
    );
  }

  Widget _build(BuildContext context, ReadingHistoryController controller) {
    final months = controller.months;
    final metric = controller.metric;
    num amount(ReadingMonth m) => switch (metric) {
      ReadingMetric.chapters => m.chapters,
      ReadingMetric.volumes => m.volumes,
    };
    final found = months.indexWhere((m) => m.month == _picked);
    final selected = found < 0 ? months.length - 1 : found;
    final shown = months.isEmpty ? null : months[selected];
    final unit = ReadingPerMonthChart.metricLabel(metric);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatisticChartHeader(
          value: switch (shown) {
            final shown? => '${amount(shown).round()}',
            null => controller.loaded ? '0' : '–',
          },
          label: AppDateUtils.formatMonth(shown?.month ?? DateTime.now()),
          trailing: widget.switchBuilder(
            metric,
            (value) => controller.metric = value,
          ),
        ),
        const SizedBox(height: 16),
        if (shown != null)
          StatisticBarChart(
            bars: [
              for (final m in months)
                (
                  value: amount(m),
                  axis: AppDateUtils.formatShortMonth(m.month),
                  semantics:
                      '${AppDateUtils.formatMonth(m.month)}, '
                      '${amount(m).round()} $unit',
                ),
            ],
            selected: selected,
            onSelected: (i) {
              if (i != selected) setState(() => _picked = months[i].month);
            },
          )
        else
          SizedBox(
            height: StatisticBarChart.height,
            child: _placeholder(context, controller),
          ),
      ],
    );
  }

  Widget _placeholder(
    BuildContext context,
    ReadingHistoryController controller,
  ) {
    final l10n = LocalizationService();
    final error = controller.error;
    if (error == null && !controller.loaded) {
      return const MbSkeleton(radius: 12);
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            error != null
                ? ErrorMessages.describe(error, l10n)
                : l10n.translate('activity_empty'),
            textAlign: TextAlign.center,
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 14,
            ),
          ),
          if (error != null)
            TextButton(
              onPressed: controller.load,
              child: Text(l10n.translate('retry')),
            ),
        ],
      ),
    );
  }
}

class ReadingMetricPills extends StatelessWidget {
  final ReadingMetric value;
  final ValueChanged<ReadingMetric> onChanged;

  const ReadingMetricPills(this.value, this.onChanged, {super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final metric in ReadingMetric.values)
        MbPill(
          label: ReadingPerMonthChart.metricLabel(metric),
          selected: metric == value,
          onTap: () => onChanged(metric),
        ),
    ],
  );
}
