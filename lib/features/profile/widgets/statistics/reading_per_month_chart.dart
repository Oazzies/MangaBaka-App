import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/date_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/profile/controllers/reading_history_controller.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/reading_month_bars.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/statistic_bar_chart.dart';

typedef ReadingMetricSwitchBuilder =
    Widget Function(ReadingMetric value, ValueChanged<ReadingMetric> onChanged);

/// Keeps its height while loading, empty or failed, so nothing below it moves.
class ReadingPerMonthChart extends StatelessWidget {
  final ReadingHistoryController controller;
  final ReadingMetricSwitchBuilder switchBuilder;

  const ReadingPerMonthChart({
    super.key,
    required this.controller,
    required this.switchBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final metricSwitch = switchBuilder(
          controller.metric,
          (value) => controller.metric = value,
        );
        if (controller.months.isNotEmpty) {
          return ReadingMonthBars(
            months: controller.months,
            metric: controller.metric,
            trailing: metricSwitch,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StatisticChartHeader(
              value: controller.loaded ? '0' : '–',
              label: AppDateUtils.formatMonth(DateTime.now()),
              trailing: metricSwitch,
            ),
            const SizedBox(height: 16),
            _placeholder(context),
          ],
        );
      },
    );
  }

  Widget _placeholder(BuildContext context) {
    final l10n = LocalizationService();
    final error = controller.error;
    if (error == null && !controller.loaded) {
      return const MbSkeleton(height: StatisticBarChart.height, radius: 12);
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: StatisticBarChart.height),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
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
          label: readingMetricLabel(metric),
          selected: metric == value,
          onTap: () => onChanged(metric),
        ),
    ],
  );
}
