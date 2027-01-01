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
import 'package:mangabaka_app/features/browse/utils/browse_navigation.dart';
import 'package:mangabaka_app/features/profile/controllers/reading_history_controller.dart';
import 'package:mangabaka_app/features/profile/screens/year_in_review_screen.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/reading_history_service.dart';
import 'package:mangabaka_app/features/profile/services/year_in_review_service.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/reading_per_month_chart.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/score_spread_chart.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/statistics_section.dart';
import 'package:mangabaka_app/features/profile/widgets/year_in_review/year_in_review_tile.dart';
import 'package:mangabaka_app/features/publisher/utils/open_publisher.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen>
    with StatisticsDataMixin {
  /// Null while signed out: only an account has a reading history.
  ReadingHistoryController? _history;

  @override
  void initState() {
    super.initState();
    initStatistics(getIt<StatisticsService>());
    if (getIt<ProfileAuthService>().isLoggedIn) {
      _history = ReadingHistoryController(getIt<ReadingHistoryService>())
        ..load();
    }
  }

  @override
  void dispose() {
    _history?.dispose();
    super.dispose();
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
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _sections(l10n),
                    ),
                  ),
          ),
        );
      },
    );
  }

  List<Widget> _sections(LocalizationService l10n) {
    final history = _history;
    final reviewYear = getIt<YearInReviewService>().years.firstOrNull;
    final sections = [
      StatisticsSection(
        title: l10n.translate('reading_stats'),
        child: _overview(l10n),
      ),
      if (history != null && reviewYear != null)
        YearInReviewTile(
          year: reviewYear,
          onTap: () => YearInReviewScreen.open(context, reviewYear),
        ),
      if (history != null)
        StatisticsSection(
          title: l10n.translate('reading_per_month'),
          card: true,
          child: ReadingPerMonthChart(
            controller: history,
            switchBuilder: ReadingMetricPills.new,
          ),
        ),
      if (statistics.scoreSpread.isNotEmpty)
        StatisticsSection(
          title: l10n.translate('score_spread'),
          card: true,
          child: ScoreSpreadChart(scores: statistics.scoreSpread),
        ),
      if (statistics.topGenres.isNotEmpty)
        StatisticsSection(
          title: l10n.translate('genres'),
          child: _counts(
            l10n,
            statistics.topGenres,
            nameOf: getIt<MetadataService>().getGenreLabel,
            onTap: (genre) => BrowseNavigation.searchByGenre(context, genre),
          ),
        ),
      if (statistics.highestRated != null || statistics.mostReread != null)
        StatisticsSection(
          title: l10n.translate('standout_picks'),
          child: _standouts(l10n),
        ),
      if (statistics.topPublishers.isNotEmpty)
        StatisticsSection(
          title: l10n.translate('library_your_publishers'),
          child: _counts(
            l10n,
            statistics.topPublishers,
            onTap: (name) => openPublisherByName(context, name),
          ),
        ),
    ];
    return [
      for (final section in sections) ...[
        section,
        const SizedBox(height: 32),
      ],
    ];
  }

  Widget _overview(LocalizationService l10n) => Column(
    children: [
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
    ],
  );

  Widget _counts(
    LocalizationService l10n,
    List<NameCount> counts, {
    String Function(String name)? nameOf,
    required ValueChanged<String> onTap,
  }) => Column(
    children: [
      for (final c in counts)
        StatisticBarRow(
          name: nameOf?.call(c.name) ?? c.name,
          label: l10n
              .translate('library_publishers_series')
              .replaceAll('{count}', '${c.count}'),
          share: c.count / counts.first.count,
          onTap: () => onTap(c.name),
        ),
    ],
  );

  Widget _standouts(LocalizationService l10n) {
    final rated = statistics.highestRated;
    final reread = statistics.mostReread;
    return Column(
      children: [
        if (rated != null)
          StandoutPickCard(
            icon: Icons.star_rounded,
            label: l10n.translate('highest_rated'),
            title: rated.series.title,
            value:
                '${l10n.translate('score')}: ${rated.libraryEntry.rating ?? 0}',
            onTap: () => _openSeriesDetail(rated),
          ),
        if (rated != null && reread != null) const SizedBox(height: 16),
        if (reread != null)
          StandoutPickCard(
            icon: Icons.replay_rounded,
            label: l10n.translate('most_reread'),
            title: reread.series.title,
            value:
                '${reread.libraryEntry.numberOfRereads} ${l10n.translate('rereads')}',
            onTap: () => _openSeriesDetail(reread),
          ),
      ],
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
