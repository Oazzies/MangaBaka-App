import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/reading_priority.dart';
import 'package:mangabaka_app/features/lists/services/library_lists_service.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';
import 'package:mangabaka_app/features/series/widgets/series_detail_fab.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/series/widgets/series_section_header.dart';
import 'package:mangabaka_app/features/series/widgets/description_section.dart';
import 'package:mangabaka_app/features/series/widgets/series_genres_section.dart';
import 'package:mangabaka_app/features/series/widgets/series_segmented_control.dart';
import 'package:mangabaka_app/features/series/widgets/series_detail_skeleton.dart';
import 'package:mangabaka_app/features/series/widgets/series_my_list_card.dart';
import 'package:mangabaka_app/features/series/widgets/series_information_card.dart';
import 'package:mangabaka_app/features/series/widgets/external_ratings_section.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class SeriesDetailWideLayout extends StatelessWidget {
  final Series series;
  final String title;
  final ValueListenable<LibraryEntry?> entry;
  final LocalizationService l10n;
  final bool isDataLoaded;
  final String selectedTab;
  final ValueChanged<String> onTabChanged;
  final Future<bool> Function(String) onStateChanged;
  final bool isLoggedIn;
  final MetadataService metadata;
  final bool isAdding;
  final VoidCallback onAdd;
  final VoidCallback onUpdateChapter;
  final VoidCallback onUpdateVolume;
  final Future<bool> Function(ReadingPriority) onUpdatePriority;
  final VoidCallback onUpdateRating;
  final VoidCallback onUpdateNote;
  final LibraryListsService? listsService;
  final VoidCallback? onEditLists;
  final VoidCallback? onOpenHistory;
  final ReleaseReminderService? reminders;
  final Function(String)? onAuthorTap;
  final Function(String)? onPublisherTap;

  /// Stays while the series loads, so its buttons keep the keyboard.
  final Widget? rightRail;

  final Widget Function(
    double hPadding, {
    bool isWide,
    bool wideRightPaddingOnly,
  })
  buildTabContent;

  const SeriesDetailWideLayout({
    super.key,
    required this.series,
    required this.title,
    required this.entry,
    required this.l10n,
    required this.isDataLoaded,
    required this.selectedTab,
    required this.onTabChanged,
    required this.onStateChanged,
    required this.isLoggedIn,
    required this.metadata,
    required this.isAdding,
    required this.onAdd,
    required this.onUpdateChapter,
    required this.onUpdateVolume,
    required this.onUpdatePriority,
    required this.onUpdateRating,
    required this.onUpdateNote,
    this.listsService,
    this.onEditLists,
    this.onOpenHistory,
    this.reminders,
    this.onAuthorTap,
    this.onPublisherTap,
    this.rightRail,
    required this.buildTabContent,
  });

  static const double _hPadding = 40.0;
  static const double _sidebarWidth = 272.0;
  static const double _columnGap = 44.0;

  @override
  Widget build(BuildContext context) {
    final rail = rightRail;
    final page = AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(opacity: animation, child: child);
      },
      child: isDataLoaded
          ? _buildContent(context)
          : Padding(
              key: const ValueKey('wide_skeleton'),
              padding: const EdgeInsets.symmetric(horizontal: _hPadding),
              child: const SeriesDetailSkeleton(isWide: true),
            ),
    );
    if (rail == null) return page;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: page),
        // The page already ends with its own padding.
        const SizedBox(width: _columnGap - _hPadding),
        SizedBox(width: _sidebarWidth, child: rail),
        const SizedBox(width: _hPadding),
      ],
    );
  }

  Widget _buildContent(BuildContext context) {
    return Padding(
      key: const ValueKey('wide_full_layout'),
      padding: const EdgeInsets.fromLTRB(_hPadding, 0, _hPadding, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: _sidebarWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ValueListenableBuilder<LibraryEntry?>(
                  valueListenable: entry,
                  builder: (context, current, _) => current == null
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: SeriesMyListCard(
                            series: series,
                            entry: current,
                            l10n: l10n,
                            onStateChanged: onStateChanged,
                            onUpdateChapter: onUpdateChapter,
                            onUpdateVolume: onUpdateVolume,
                            onUpdatePriority: onUpdatePriority,
                            onUpdateRating: onUpdateRating,
                            onUpdateNote: onUpdateNote,
                            listsService: listsService,
                            onEditLists: onEditLists,
                            onOpenHistory: onOpenHistory,
                            reminders: reminders,
                          ),
                        ),
                ),
                SeriesInformationCard(
                  series: series,
                  l10n: l10n,
                  onAuthorTap: onAuthorTap,
                  onPublisherTap: onPublisherTap,
                ),
                ValueListenableBuilder<LibraryEntry?>(
                  valueListenable: entry,
                  builder: (context, current, _) =>
                      current != null || !isLoggedIn
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 18),
                          child: SeriesAddToLibraryButton(
                            isAdding: isAdding,
                            onAdd: onAdd,
                          ),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(width: _columnGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SeriesSegmentedControl(
                  selectedTab: selectedTab,
                  onTabChanged: onTabChanged,
                  horizontalPadding: 0,
                ),
                Divider(height: 1, thickness: 1, color: context.colors.border),
                if (selectedTab == 'Info') _buildInfoPanel(),
                const SizedBox(height: 32),
                buildTabContent(0, isWide: true, wideRightPaddingOnly: false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoPanel() {
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExternalRatingsSection(series: series),
          if (series.description.isNotEmpty) ...[
            SeriesSectionHeader(title: l10n.translate('description')),
            DescriptionSection(description: series.description),
            const SizedBox(height: 32),
          ],
          SeriesGenresSection(series: series, l10n: l10n, metadata: metadata),
        ],
      ),
    );
  }
}
