import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

/// A series row in the related and similar tabs: prefetched on hover, opened on tap.
class SeriesTabTile extends StatelessWidget {
  final Series series;
  final SeriesListDeps deps;
  final String heroTagPrefix;
  final AppListStyle? listStyle;

  const SeriesTabTile({
    super.key,
    required this.series,
    required this.deps,
    required this.heroTagPrefix,
    this.listStyle,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => deps.prefetch(series.id),
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          AppTransitions.slideUp(
            SeriesDetailScreen(series: series, heroTagPrefix: heroTagPrefix),
          ),
        ),
        child: EntryListItem(
          series: series,
          deps: deps,
          heroTagPrefix: heroTagPrefix,
          listStyle: listStyle,
        ),
      ),
    );
  }
}
