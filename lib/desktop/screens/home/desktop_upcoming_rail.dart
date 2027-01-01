import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/browse/widgets/results/load_more_footer.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/widgets/home_load_failed.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_cover.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_day_label.dart';
import 'package:mangabaka_app/features/series/utils/series_labels.dart';
import 'package:mangabaka_app/desktop/widgets/series_hover_preview.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';

part 'desktop_upcoming_headers_part.dart';
part 'desktop_upcoming_cards_part.dart';

class DesktopUpcomingRail extends StatelessWidget {
  /// The docked rail clears the window controls floating over it; the overlay sits below the header.
  final double topPadding;
  final UpcomingData data;
  final bool loading;
  final bool loadingMore;
  final bool loadMoreFailed;
  final VoidCallback onLoadMore;

  /// Given when the last load failed.
  final VoidCallback? onRetry;

  final VoidCallback onOpenCalendar;
  final ValueChanged<UpcomingRelease> onOpenRelease;

  /// Lifted out so the docked and overlay copies of the rail agree.
  final ValueNotifier<DesktopUpcomingView> view;

  const DesktopUpcomingRail({
    super.key,
    required this.data,
    required this.loading,
    required this.loadingMore,
    required this.loadMoreFailed,
    required this.onLoadMore,
    this.onRetry,
    required this.onOpenCalendar,
    required this.onOpenRelease,
    required this.view,
    this.topPadding = 56,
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

  const DesktopUpcomingView({
    this.onlyLibrary = false,
    this.collapsed = const {},
  });

  DesktopUpcomingView toggled(String key) => DesktopUpcomingView(
    onlyLibrary: onlyLibrary,
    collapsed: collapsed.contains(key)
        ? ({...collapsed}..remove(key))
        : {...collapsed, key},
  );
}

/// One row of the lazily built list: a date header or a release.
typedef _RailRow = ({UpcomingDay? group, UpcomingRelease? release});

class _DesktopUpcomingRailBody extends StatelessWidget {
  final DesktopUpcomingRail rail;
  final DesktopUpcomingView view;

  const _DesktopUpcomingRailBody({required this.rail, required this.view});

  UpcomingData get _data => rail.data;

  void _setView(DesktopUpcomingView v) => rail.view.value = v;

  List<_RailRow> _rows(Iterable<UpcomingRelease> releases) {
    final rows = <_RailRow>[];
    for (final group in _data.byDay(releases)) {
      rows.add((group: group, release: null));
      if (view.collapsed.contains(_dateGroupKey(group.day))) continue;
      for (final release in group.releases) {
        rows.add((group: null, release: release));
      }
    }
    return rows;
  }

  Widget _groupedList(
    List<UpcomingRelease> releases,
    LocalizationService l10n,
  ) {
    final rows = _rows(releases);
    final showFooter = _data.hasMore && !view.onlyLibrary;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: rows.length + (showFooter ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == rows.length) return _footer(l10n);
        final row = rows[i];
        final group = row.group;
        if (group != null) {
          final key = _dateGroupKey(group.day);
          return _DateHeader(
            date: group.day,
            first: i == 0,
            l10n: l10n,
            isCollapsed: view.collapsed.contains(key),
            onToggle: () => _setView(view.toggled(key)),
          );
        }
        final release = row.release!;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _UpcomingReleaseCard(
            data: _data,
            release: release,
            onOpen: () => rail.onOpenRelease(release),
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

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final onlyLibrary = view.onlyLibrary;
    final releases = onlyLibrary
        ? _data.releases.where((r) => _data.isInLibrary(r.work)).toList()
        : _data.releases;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, rail.topPadding, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.translate('upcoming_releases').toUpperCase(),
                      style: AppTypography.display(
                        color: context.colors.text,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DesktopIconButton(
                    icon: Icons.arrow_forward_rounded,
                    tooltip: l10n.translate('view_all'),
                    onPressed: rail.onOpenCalendar,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DesktopSegmented<bool>(
                value: onlyLibrary,
                segments: [
                  (false, l10n.translate('all'), null),
                  (true, l10n.translate('upcoming_from_library'), null),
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
          child: rail.loading && _data.works.isEmpty
              ? const _UpcomingSkeleton()
              : _data.works.isEmpty && rail.onRetry != null
              ? HomeLoadFailed(onRetry: rail.onRetry!)
              : releases.isEmpty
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
              : _groupedList(releases, l10n),
        ),
      ],
    );
  }
}
