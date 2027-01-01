import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/profile/controllers/reading_history_controller.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/reading_month_bars.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/reading_per_month_chart.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/score_spread_chart.dart';

/// Reading per month and the score spread, side by side where both have room.
class DesktopProfileCharts extends StatelessWidget {
  static const double _besideFrom = 820;
  static const double _gap = 16;

  final ReadingHistoryController history;

  /// Null until they are known, empty when nothing is rated.
  final List<int>? scores;

  const DesktopProfileCharts({
    super.key,
    required this.history,
    required this.scores,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final months = _card(
      l10n.translate('reading_per_month'),
      ReadingPerMonthChart(
        controller: history,
        switchBuilder: DesktopMetricSwitch.new,
      ),
    );
    final spread = scores?.isEmpty ?? false
        ? null
        : _card(
            l10n.translate('score_spread'),
            ScoreSpreadChart(scores: scores),
          );
    return DerivedLayoutBuilder<bool>(
      derive: (constraints) => constraints.maxWidth >= _besideFrom,
      // One Flex in both layouts, so a chart keeps what was picked.
      builder: (context, beside) => Flex(
        direction: beside ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: beside
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            flex: beside ? 1 : 0,
            fit: beside ? FlexFit.tight : FlexFit.loose,
            child: months,
          ),
          if (spread != null) ...[
            const SizedBox(width: _gap, height: _gap),
            Flexible(
              flex: beside ? 1 : 0,
              fit: beside ? FlexFit.tight : FlexFit.loose,
              child: spread,
            ),
          ],
        ],
      ),
    );
  }

  static Widget _card(String title, Widget chart) => DesktopCard(
    showBorder: false,
    padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesktopSectionTitle(title: title),
        chart,
      ],
    ),
  );
}

class DesktopMetricSwitch extends StatelessWidget {
  final ReadingMetric value;
  final ValueChanged<ReadingMetric> onChanged;

  const DesktopMetricSwitch(this.value, this.onChanged, {super.key});

  @override
  Widget build(BuildContext context) => DesktopSegmented<ReadingMetric>(
    segments: [
      for (final metric in ReadingMetric.values)
        (metric, readingMetricLabel(metric), null),
    ],
    value: value,
    onChanged: onChanged,
  );
}

/// Names with their count and a bar for their share of the largest.
class DesktopCountsCard extends StatelessWidget {
  final String title;
  final List<NameCount> counts;
  final String Function(String name)? nameOf;
  final ValueChanged<String> onTap;

  const DesktopCountsCard({
    super.key,
    required this.title,
    required this.counts,
    this.nameOf,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final c = context.colors;
    return DesktopCard(
      showBorder: false,
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopSectionTitle(
            title: title,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          ),
          for (final count in counts)
            DesktopHoverSurface(
              onTap: () => onTap(count.name),
              borderRadius: BorderRadius.circular(10),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          nameOf?.call(count.name) ?? count.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.sans(
                            color: c.text,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        l10n
                            .translate('library_publishers_series')
                            .replaceAll('{count}', '${count.count}'),
                        style: AppTypography.displayLabel(
                          color: c.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: count.count / counts.first.count,
                      minHeight: 5,
                      backgroundColor: c.surfaceRaised,
                      valueColor: AlwaysStoppedAnimation(c.accent),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
