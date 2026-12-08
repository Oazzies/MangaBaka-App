import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item.dart';
import 'package:mangabaka_app/features/series/models/series.dart' as api;
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/list_style_switch.dart';
import 'package:mangabaka_app/core/widgets/dynamic_row_height_grid.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_series_row.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_refresh_indicator.dart';
import 'package:mangabaka_app/features/library/widgets/selectable_entry_frame.dart';

class LibraryGridList extends StatelessWidget {
  final List<LibraryEntry> items;
  final String tabKey;
  final ScrollController scrollController;
  final RefreshCallback onRefresh;
  final Function(api.Series) onItemTap;
  final SeriesListDeps deps;

  /// Series ids drawn as selected; the owner decides what a tap does while selecting.
  final Set<String> selectedIds;

  /// Draws the selection marks with nothing selected yet; defaults to having a selection.
  final bool? selecting;
  final ValueChanged<api.Series>? onItemLongPress;

  /// Replaces the "no results" placeholder when [items] is empty.
  final Widget? empty;

  /// Extra scroll room past the last row, so it can scroll out from under a floating bar.
  final double bottomInset;

  const LibraryGridList({
    super.key,
    required this.items,
    required this.tabKey,
    required this.scrollController,
    required this.onRefresh,
    required this.onItemTap,
    required this.deps,
    this.selectedIds = const {},
    this.selecting,
    this.onItemLongPress,
    this.empty,
    this.bottomInset = 0,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();

    return MbRefreshIndicator(
      onRefresh: onRefresh,
      child: items.isEmpty
          ? CustomScrollView(
              controller: scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  child: empty ?? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 48,
                          color: context.colors.textMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.translate('no_results'),
                          style: AppTypography.sans(
                            color: context.colors.textMuted,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : ListStyleSwitchGate(child: _buildList(context)),
    );
  }

  Widget _buildEntryItem(LibraryEntry entry, AppListStyle activeStyle) {
    final longPress = onItemLongPress;
    final item = EntryListItem(
      key: ValueKey('${activeStyle.name}_${entry.series.id}'),
      series: entry.series,
      deps: deps,
      isLibrary: true,
      // Spares each row its own database watch, which made scrolling stutter.
      previewEntry: entry,
      heroTagPrefix: 'library',
      listStyle: activeStyle,
    );
    final row = MouseRegion(
      onEnter: (_) => deps.prefetch(entry.series.id),
      child: GestureDetector(
        onTap: () => onItemTap(entry.series),
        onLongPress: longPress == null ? null : () => longPress(entry.series),
        onSecondaryTap: longPress == null
            ? null
            : () => longPress(entry.series),
        // heroTagPrefix must match the 'library' prefix the screen opens the detail page with.
        child: SelectableEntryFrame(
          selecting: selecting ?? selectedIds.isNotEmpty,
          selected: selectedIds.contains(entry.series.id),
          child: item,
        ),
      ),
    );
    return FocusableActionDetector(
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            onItemTap(entry.series);
            return null;
          },
        ),
      },
      child: row,
    );
  }

  Widget _buildList(BuildContext context) {
    return ListenableBuilder(
      listenable: SettingsManager(),
      builder: (context, _) {
        final settings = SettingsManager();
        final activeStyle = settings.resolvedLibraryListStyle;
        final isGrid = activeStyle.isGrid;

        if (isGrid) {
          final columns = settings.resolvedLibraryGridColumnCount;

          final isCompactGrid = activeStyle == AppListStyle.compactGrid;

          Widget buildGridContent(BuildContext context, int calculatedColumns) {
            if (isCompactGrid) {
              return DynamicRowHeightGrid(
                controller: scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + bottomInset),
                crossAxisCount: calculatedColumns,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                itemCount: items.length,
                itemBuilder: (context, index) =>
                    _buildEntryItem(items[index], activeStyle),
              );
            }

            return GridView.builder(
              controller: scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              scrollCacheExtent: const ScrollCacheExtent.pixels(500),
              padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + bottomInset),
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
              itemCount: items.length,
              itemBuilder: (context, index) =>
                  _buildEntryItem(items[index], activeStyle),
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
            final expectedWidth = columns * 160.0 + (columns - 1) * 10.0 + 24.0;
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
          physics: const AlwaysScrollableScrollPhysics(),
          scrollCacheExtent: const ScrollCacheExtent.pixels(500),
          padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset),
          itemCount: items.length,
          itemBuilder: (context, index) =>
              _buildEntryItem(items[index], activeStyle),
        );

        if (!DesktopLayout.isActive(context)) return list;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: DesktopSeriesListHeader(style: activeStyle),
            ),
            Expanded(child: list),
          ],
        );
      },
    );
  }
}
