import 'package:mangabaka_app/core/widgets/list_style_switch.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/widgets/dynamic_row_height_grid.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_series_row.dart';
import 'package:mangabaka_app/features/browse/widgets/results/load_more_footer.dart';

class BrowseResultsList extends StatelessWidget {
  final List<Series> results;
  final ScrollController scrollController;
  final bool isLoading;
  final bool loadMoreFailed;
  final VoidCallback? onRetryLoadMore;
  final bool shouldShowRanking;
  final Function(Series) onSeriesTap;
  final String? heroTagPrefix;
  final SeriesListDeps deps;

  const BrowseResultsList({
    required this.results,
    required this.scrollController,
    required this.isLoading,
    this.loadMoreFailed = false,
    this.onRetryLoadMore,
    required this.shouldShowRanking,
    required this.onSeriesTap,
    required this.deps,
    this.heroTagPrefix,
    super.key,
  });

  bool get _hasFooter => LoadMoreFooter.isShown(
    loading: isLoading && results.isNotEmpty,
    failed: loadMoreFailed,
  );

  Widget _footer() => LoadMoreFooter(
    loading: isLoading,
    failed: loadMoreFailed,
    onRetry: onRetryLoadMore,
  );

  @override
  Widget build(BuildContext context) {
    return ListStyleSwitchGate(
      child: ListenableBuilder(
        listenable: SettingsManager(),
        builder: (context, _) {
          final settings = SettingsManager();
          final activeStyle = settings.resolvedBrowseListStyle;
          final isGrid = activeStyle.isGrid;

          if (isGrid) {
            final columns = settings.resolvedBrowseGridColumnCount;

            final isCompactGrid = activeStyle == AppListStyle.compactGrid;

            Widget buildGridContent(
              BuildContext context,
              int calculatedColumns,
            ) {
              final itemCount = results.length + (_hasFooter ? 1 : 0);

              if (isCompactGrid) {
                return DynamicRowHeightGrid(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  crossAxisCount: calculatedColumns,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  itemCount: itemCount,
                  itemBuilder: (context, index) {
                    if (index >= results.length) return _footer();

                    final series = results[index];
                    return MbEntrance(
                      index: index,
                      child: MbTappable(
                        onTap: () => onSeriesTap(series),
                        pressedScale: 0.98,
                        child: shouldShowRanking
                            ? EntryListItem(
                                key: ValueKey(
                                  '${activeStyle.name}_${series.id}',
                                ),
                                series: series,
                                deps: deps,
                                ranking: index + 1,
                                heroTagPrefix: heroTagPrefix,
                                listStyle: activeStyle,
                              )
                            : EntryListItem(
                                key: ValueKey(
                                  '${activeStyle.name}_${series.id}',
                                ),
                                series: series,
                                deps: deps,
                                heroTagPrefix: heroTagPrefix,
                                listStyle: activeStyle,
                              ),
                      ),
                    );
                  },
                );
              }

              return GridView.builder(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(vertical: 12),
                gridDelegate: columns > 0
                    ? SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        childAspectRatio: activeStyle.childAspectRatio,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      )
                    : SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 160,
                        childAspectRatio: activeStyle.childAspectRatio,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                itemCount: itemCount,
                itemBuilder: (context, index) {
                  if (index >= results.length) return _footer();

                  final series = results[index];
                  return MbEntrance(
                    index: index,
                    child: MbTappable(
                      onTap: () => onSeriesTap(series),
                      pressedScale: 0.98,
                      child: shouldShowRanking
                          ? EntryListItem(
                              key: ValueKey('${activeStyle.name}_${series.id}'),
                              series: series,
                              deps: deps,
                              ranking: index + 1,
                              heroTagPrefix: heroTagPrefix,
                              listStyle: activeStyle,
                            )
                          : EntryListItem(
                              key: ValueKey('${activeStyle.name}_${series.id}'),
                              series: series,
                              deps: deps,
                              heroTagPrefix: heroTagPrefix,
                              listStyle: activeStyle,
                            ),
                    ),
                  );
                },
              );
            }

            if (columns == 0) {
              return DerivedLayoutBuilder<int>(
                derive: (constraints) =>
                    ((constraints.maxWidth + 10) / 170).ceil().clamp(1, 12),
                builder: buildGridContent,
              );
            } else {
              final Widget grid = buildGridContent(context, columns);
              final expectedWidth = columns * 160.0 + (columns - 1) * 10.0;
              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: expectedWidth),
                  child: grid,
                ),
              );
            }
          }

          final list = ListView.builder(
            controller: scrollController,
            itemCount: results.length + (_hasFooter ? 1 : 0),
            itemBuilder: (context, index) {
              if (index >= results.length) return _footer();

              final series = results[index];
              return InkWell(
                onTap: () => onSeriesTap(series),
                child: shouldShowRanking
                    ? EntryListItem(
                        key: ValueKey('${activeStyle.name}_${series.id}'),
                        series: series,
                        deps: deps,
                        ranking: index + 1,
                        heroTagPrefix: heroTagPrefix,
                        listStyle: activeStyle,
                      )
                    : EntryListItem(
                        key: ValueKey('${activeStyle.name}_${series.id}'),
                        series: series,
                        deps: deps,
                        heroTagPrefix: heroTagPrefix,
                        listStyle: activeStyle,
                      ),
              );
            },
          );

          if (!DesktopLayout.isActive(context)) return list;
          return Column(
            children: [
              DesktopSeriesListHeader(style: activeStyle),
              Expanded(child: list),
            ],
          );
        },
      ),
    );
  }
}
