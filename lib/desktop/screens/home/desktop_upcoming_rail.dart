import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_upcoming_cover.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/browse/widgets/results/load_more_footer.dart';
import 'package:mangabaka_app/features/home/services/upcoming_loader.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/services/series_cover_queue.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/desktop/widgets/series_hover_preview.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';

part 'desktop_upcoming_headers_part.dart';
part 'desktop_upcoming_cards_part.dart';

class DesktopUpcomingRail extends StatelessWidget {
  /// The docked rail clears the window controls floating over it; the overlay sits below the header.
  final double topPadding;
  final SeriesService seriesService;

  /// Fills in covers for works with neither their own nor a library one.
  final SeriesCoverQueue covers;

  /// False while the slide-over is closed, so its built cards ask for no covers.
  final bool onScreen;
  final UpcomingData data;
  final bool loading;
  final bool loadingMore;
  final bool loadMoreFailed;
  final VoidCallback onLoadMore;

  /// Lifted out so the docked and overlay copies of the rail agree.
  final ValueNotifier<DesktopUpcomingView> view;

  const DesktopUpcomingRail({
    super.key,
    required this.seriesService,
    required this.covers,
    required this.data,
    required this.loading,
    required this.loadingMore,
    required this.loadMoreFailed,
    required this.onLoadMore,
    required this.view,
    this.topPadding = 56,
    this.onScreen = true,
  });

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: view,
    builder: (context, v, _) => _DesktopUpcomingRailBody(rail: this, view: v),
  );
}

/// Which works the rail lists, and which date groups are folded away.
@immutable
class DesktopUpcomingView {
  final bool onlyLibrary;
  final Set<String> collapsed;

  const DesktopUpcomingView({this.onlyLibrary = false, this.collapsed = const {}});

  DesktopUpcomingView toggled(String key) => DesktopUpcomingView(
    onlyLibrary: onlyLibrary,
    collapsed: collapsed.contains(key)
        ? ({...collapsed}..remove(key))
        : {...collapsed, key},
  );
}

/// One row of the lazily built list: a date header, a work, or the footer.
typedef _RailRow = ({_DateGroup? group, SeriesWork? work});

class _DesktopUpcomingRailBody extends StatelessWidget {
  final DesktopUpcomingRail rail;
  final DesktopUpcomingView view;

  const _DesktopUpcomingRailBody({required this.rail, required this.view});

  UpcomingData get _data => rail.data;

  void _setView(DesktopUpcomingView v) => rail.view.value = v;

  List<_RailRow> _rows(List<SeriesWork> works) {
    final rows = <_RailRow>[];
    for (final group in _groupByDate(works)) {
      rows.add((group: group, work: null));
      if (view.collapsed.contains(_dateGroupKey(group.date))) continue;
      for (final work in group.works) {
        rows.add((group: null, work: work));
      }
    }
    return rows;
  }

  Widget _groupedList(List<SeriesWork> works, LocalizationService l10n) {
    final rows = _rows(works);
    final showFooter = _data.hasMore && !view.onlyLibrary;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      // Cards build only once on screen, so only those ask the cover queue.
      scrollCacheExtent: const ScrollCacheExtent.pixels(0),
      itemCount: rows.length + (showFooter ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == rows.length) return _footer(l10n);
        final row = rows[i];
        final group = row.group;
        if (group != null) {
          final key = _dateGroupKey(group.date);
          return _DateHeader(
            date: group.date,
            first: i == 0,
            l10n: l10n,
            isCollapsed: view.collapsed.contains(key),
            onToggle: () => _setView(view.toggled(key)),
          );
        }
        final work = row.work!;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _UpcomingWorkCard(
            work: work,
            seriesService: rail.seriesService,
            covers: rail.covers,
            onScreen: rail.onScreen,
            inLibrary: _data.isInLibrary(work),
            coverUrl: _data.coverFor(work),
          ),
        );
      },
    );
  }

  Widget _footer(LocalizationService l10n) {
    if (rail.loadingMore || rail.loadMoreFailed) {
      return LoadMoreFooter(
        loading: rail.loadingMore,
        failed: rail.loadMoreFailed,
        onRetry: rail.onLoadMore,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: DesktopPillButton(
        label: l10n.translate('upcoming_load_more'),
        icon: Icons.expand_more_rounded,
        onPressed: rail.onLoadMore,
      ),
    );
  }

  String _dateGroupKey(DateTime? date) {
    if (date == null) return 'tba';
    return '${date.year}-${date.month}-${date.day}';
  }

  List<_DateGroup> _groupByDate(List<SeriesWork> works) {
    final byDay = <DateTime, List<SeriesWork>>{};
    final undated = <SeriesWork>[];
    for (final w in works) {
      final d = UpcomingData.dayOf(w);
      if (d == null) {
        undated.add(w);
      } else {
        byDay.putIfAbsent(d, () => []).add(w);
      }
    }
    final days = byDay.keys.toList()..sort();
    return [
      for (final d in days) _DateGroup(d, byDay[d]!),
      if (undated.isNotEmpty) _DateGroup(null, undated),
    ];
  }


  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final onlyLibrary = view.onlyLibrary;
    final waitingForLibrary =
        onlyLibrary && !_data.libraryReady && _data.librarySeriesIds.isEmpty;
    final displayedWorks = onlyLibrary
        ? _data.works.where(_data.isInLibrary).toList()
        : _data.works;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, rail.topPadding, 28, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.translate('upcoming_releases').toUpperCase(),
                style: AppTypography.display(
                  color: context.colors.text,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 12),
              DesktopSegmented<bool>(
                value: onlyLibrary,
                segments: [
                  (false, l10n.translate('all'), null),
                  (true, l10n.translate('library'), null),
                ],
                onChanged: (val) => _setView(
                  DesktopUpcomingView(
                    onlyLibrary: val,
                    collapsed: view.collapsed,
                  ),
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: context.colors.border),
        Expanded(
          child: (rail.loading && displayedWorks.isEmpty) || waitingForLibrary
              ? const Center(child: MbSpinner())
              : displayedWorks.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text(
                      onlyLibrary
                          ? l10n.translate('no_upcoming_in_library')
                          : l10n.translate('no_results'),
                      textAlign: TextAlign.center,
                      style: AppTypography.sans(
                        color: context.colors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                )
              : _groupedList(displayedWorks, l10n),
        ),
      ],
    );
  }
}
