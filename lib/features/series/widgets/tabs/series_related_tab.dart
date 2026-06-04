import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/series/widgets/series_section_header.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';

class SeriesRelatedTab extends StatelessWidget {
  final List<Series>? related;
  final LocalizationService l10n;
  final double horizontalPadding;

  final String? currentSeriesId;
  final String? heroTagPrefix;

  const SeriesRelatedTab({
    super.key, 
    this.related, 
    required this.l10n,
    this.horizontalPadding = 16.0,
    this.currentSeriesId,
    this.heroTagPrefix,
  });

  @override
  Widget build(BuildContext context) {
    if (related == null) {
      return const Center(child: Padding(padding: EdgeInsets.all(32.0), child: CircularProgressIndicator()));
    }
    // Filter out the current series and any duplicate IDs to prevent Hero tag collisions
    final uniqueRelated = <String, Series>{};
    for (final s in related!) {
      if (s.id != currentSeriesId) {
        uniqueRelated[s.id] = s;
      }
    }
    final finalRelated = uniqueRelated.values.toList();

    if (finalRelated.isEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(32.0), child: Text(l10n.translate('no_related_series'))));
    }
    
    return ListenableBuilder(
      listenable: SettingsManager(),
      builder: (context, _) {
        final settings = SettingsManager();
        final style = settings.separateListStyles
            ? settings.browseListStyle
            : settings.currentListStyle;

        return Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SeriesSectionHeader(title: l10n.translate('tab_related')),
              if (style.isGrid)
                _buildGrid(settings, finalRelated)
              else
                _buildList(finalRelated),
            ],
          ),
        );
      },
    );
  }

  Widget _buildList(List<Series> series) {
    return ListView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: series.length,
      itemBuilder: (context, index) =>
          EntryListItem(series: series[index], heroTagPrefix: heroTagPrefix),
    );
  }

  Widget _buildGrid(SettingsManager settings, List<Series> series) {
    final columns = settings.separateGridColumnCounts
        ? settings.browseGridColumnCount
        : settings.gridColumnCount;

    return GridView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: columns > 0
          ? SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              childAspectRatio: 0.65,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            )
          : const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 160,
              childAspectRatio: 0.65,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
      itemCount: series.length,
      itemBuilder: (context, index) =>
          EntryListItem(series: series[index], heroTagPrefix: heroTagPrefix),
    );
  }
}
