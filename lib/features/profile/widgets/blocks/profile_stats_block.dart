import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/profile/models/profile_block_data.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/statistic_card.dart';

/// `stats_overview`: the same tiles as your own profile's overview, for anyone's public entries.
class ProfileStatsBlock extends StatelessWidget {
  /// Four tiles a row from here; two below.
  static const double _fourFrom = 560;
  static const double _spacing = 12;

  final ProfileStats stats;
  final ProfileBlockOptions options;

  const ProfileStatsBlock({
    super.key,
    required this.stats,
    required this.options,
  });

  static String _number(num value) => value == value.roundToDouble()
      ? '${value.round()}'
      : value.toStringAsFixed(1);

  static String _percent(double? value) =>
      value == null ? '–' : '${_number(value)}%';

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final rails = options.rails;
    final mean = stats.meanScore;
    final tiles = [
      StatisticCard(
        icon: Icons.book,
        label: l10n.translate('total_series'),
        value: '${stats.totalSeries}',
      ),
      StatisticCard(
        icon: Icons.article,
        label: l10n.translate('chapters_read'),
        value: _number(stats.chaptersRead),
      ),
      StatisticCard(
        icon: Icons.library_books,
        label: l10n.translate('volumes_read'),
        value: _number(stats.volumesRead),
      ),
      StatisticCard(
        icon: Icons.star,
        label: l10n.translate('mean_score'),
        value: mean == null ? '–' : mean.toStringAsFixed(1),
      ),
      StatisticCard(
        icon: Icons.donut_large_rounded,
        label: l10n.translate('completion'),
        value: _percent(stats.completionRate),
      ),
      StatisticCard(
        icon: Icons.flag_rounded,
        label: l10n.translate('finish_rate'),
        value: _percent(stats.finishedRate),
      ),
      StatisticCard(
        icon: Icons.replay_rounded,
        label: l10n.translate('total_rereads'),
        value: '${stats.totalRereads}',
      ),
      StatisticCard(
        icon: Icons.calendar_today_rounded,
        label: l10n.translate('profile_library_age'),
        value: l10n
            .translate('profile_days')
            .replaceAll('{n}', '${stats.libraryAgeDays}'),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        rails.heading(context, l10n.translate('at_a_glance')),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: rails.gutter),
          child: DerivedLayoutBuilder<int>(
            derive: (constraints) => constraints.maxWidth >= _fourFrom ? 4 : 2,
            builder: (context, columns) => Column(
              children: [
                for (var row = 0; row * columns < tiles.length; row++) ...[
                  if (row > 0) const SizedBox(height: _spacing),
                  Row(
                    children: [
                      for (var col = 0; col < columns; col++) ...[
                        if (col > 0) const SizedBox(width: _spacing),
                        Expanded(child: tiles[row * columns + col]),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
