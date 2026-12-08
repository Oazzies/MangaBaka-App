import 'package:mangabaka_app/features/profile/widgets/statistics/statistics_data_mixin.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/standout_pick_card.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/statistic_card.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/library/services/mappers/db_to_api_mapper.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/publisher/utils/open_publisher.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen>
    with StatisticsDataMixin {
  @override
  void initState() {
    super.initState();
    initStatistics(getIt<StatisticsService>());
  }

  void _openSeriesDetail(LibraryEntryWithSeries entry) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SeriesDetailScreen(
          series: DbToApiMapper.seriesFromDb(entry.series),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocalizationService(),
      builder: (context, _) {
        final l10n = LocalizationService();

        return Scaffold(
          backgroundColor: context.colors.background,
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.pop(context),
            ),
            centerTitle: true,
            title: Text(
              l10n.translate('statistics').toUpperCase(),
              style: AppTypography.display(
                color: context.colors.text,
                fontSize: 20,
              ),
            ),
          ),
          body: WidgetUtils.responsiveConstraint(
            loading
                ? const Center(child: MbSpinner())
                : error != null
                ? Center(child: Text(error!))
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.translate('reading_stats').toUpperCase(),
                          style: AppTypography.display(
                            color: context.colors.text,
                            fontSize: 20,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildStatRow([
                          _StatData(
                            Icons.book,
                            l10n.translate('total_series'),
                            '${totals.totalSeries}',
                          ),
                          _StatData(
                            Icons.article,
                            l10n.translate('chapters_read'),
                            '${totals.chaptersRead}',
                          ),
                        ]),
                        const SizedBox(height: 16),
                        _buildStatRow([
                          _StatData(
                            Icons.library_books,
                            l10n.translate('volumes_read'),
                            '${totals.volumesRead}',
                          ),
                          _StatData(
                            Icons.check_circle,
                            l10n.translate('completion'),
                            '${totals.completionRate.toStringAsFixed(1)}%',
                          ),
                        ]),
                        const SizedBox(height: 16),
                        _buildStatRow([
                          _StatData(
                            Icons.replay_rounded,
                            l10n.translate('total_rereads'),
                            '${totals.totalRereads}',
                          ),
                          _StatData(
                            Icons.star,
                            l10n.translate('mean_score'),
                            totals.meanScore.toStringAsFixed(1),
                          ),
                        ]),
                        const SizedBox(height: 16),
                        _buildStatRow([
                          _StatData(
                            Icons.flag,
                            l10n.translate('finish_rate'),
                            '${totals.finishRate.toStringAsFixed(1)}%',
                          ),
                        ]),
                        const SizedBox(height: 32),
                        Text(
                          l10n.translate('standout_picks').toUpperCase(),
                          style: AppTypography.display(
                            color: context.colors.text,
                            fontSize: 20,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (statistics.highestRated != null)
                          StandoutPickCard(
                            icon: Icons.star_rounded,
                            label: l10n.translate('highest_rated'),
                            title: statistics.highestRated!.series.title,
                            value:
                                '${l10n.translate('score')}: ${statistics.highestRated!.libraryEntry.rating ?? 0}',
                            onTap: () =>
                                _openSeriesDetail(statistics.highestRated!),
                          ),
                        if (statistics.mostReread != null) ...[
                          const SizedBox(height: 16),
                          StandoutPickCard(
                            icon: Icons.replay_rounded,
                            label: l10n.translate('most_reread'),
                            title: statistics.mostReread!.series.title,
                            value:
                                '${statistics.mostReread!.libraryEntry.numberOfRereads} ${l10n.translate('rereads')}',
                            onTap: () =>
                                _openSeriesDetail(statistics.mostReread!),
                          ),
                        ],
                        if (statistics.topPublishers.isNotEmpty) ...[
                          const SizedBox(height: 32),
                          Text(
                            l10n
                                .translate('library_your_publishers')
                                .toUpperCase(),
                            style: AppTypography.display(
                              color: context.colors.text,
                              fontSize: 20,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          for (final p in statistics.topPublishers)
                            _PublisherStatRow(
                              name: p.name,
                              count: p.count,
                              max: statistics.topPublishers.first.count,
                              label: l10n
                                  .translate('library_publishers_series')
                                  .replaceAll('{count}', '${p.count}'),
                              onTap: () => openPublisherByName(context, p.name),
                            ),
                        ],
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildStatRow(List<_StatData> stats) {
    return Row(
      children: [
        for (int i = 0; i < stats.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i < stats.length - 1 ? 16 : 0),
              child: StatisticCard(
                icon: stats[i].icon,
                label: stats[i].label,
                value: stats[i].value,
              ),
            ),
          ),
      ],
    );
  }
}

class _StatData {
  final IconData icon;
  final String label;
  final String value;

  const _StatData(this.icon, this.label, this.value);
}

class _PublisherStatRow extends StatelessWidget {
  final String name;
  final int count;
  final int max;
  final String label;
  final VoidCallback onTap;

  const _PublisherStatRow({
    required this.name,
    required this.count,
    required this.max,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.sans(
                      color: context.colors.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: AppTypography.sans(
                    color: context.colors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: max == 0 ? 0 : count / max,
                minHeight: 6,
                backgroundColor: context.colors.surfaceRaised,
                valueColor: AlwaysStoppedAnimation(context.colors.accent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
