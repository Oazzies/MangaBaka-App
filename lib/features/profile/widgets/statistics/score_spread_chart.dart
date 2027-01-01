import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/statistic_bar_chart.dart';

class ScoreSpreadChart extends StatefulWidget {
  /// Ten steps of ten points, 1–10 first.
  final List<int> scores;

  const ScoreSpreadChart({super.key, required this.scores});

  @override
  State<ScoreSpreadChart> createState() => _ScoreSpreadChartState();
}

class _ScoreSpreadChartState extends State<ScoreSpreadChart> {
  /// Null is the most common score.
  int? _picked;

  static String _range(int i) => LocalizationService()
      .translate('score_range')
      .replaceAll('{from}', '${i * 10 + 1}')
      .replaceAll('{to}', '${i * 10 + 10}');

  @override
  Widget build(BuildContext context) {
    final scores = widget.scores;
    var selected = _picked ?? 0;
    if (_picked == null) {
      for (var i = 1; i < scores.length; i++) {
        if (scores[i] >= scores[selected]) selected = i;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatisticChartHeader(
          value: '${scores[selected]}',
          label: _range(selected),
        ),
        const SizedBox(height: 16),
        StatisticBarChart(
          bars: [
            for (final (i, count) in scores.indexed)
              (
                value: count,
                axis: '${i * 10 + 10}',
                semantics: '${_range(i)}, $count',
              ),
          ],
          selected: selected,
          onSelected: (i) {
            if (i != _picked) setState(() => _picked = i);
          },
        ),
      ],
    );
  }
}
