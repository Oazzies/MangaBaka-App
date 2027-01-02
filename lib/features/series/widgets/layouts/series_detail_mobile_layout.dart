import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/reading_priority.dart';
import 'package:mangabaka_app/features/lists/services/library_lists_service.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';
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
import 'package:mangabaka_app/features/series/widgets/series_tab_swipe.dart';
import 'package:mangabaka_app/features/series/widgets/external_ratings_section.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class SeriesDetailMobileLayout extends StatelessWidget {
  final Series series;
  final String title;
  final ValueListenable<LibraryEntry?> entry;
  final LocalizationService l10n;
  final bool isDataLoaded;
  final String selectedTab;
  final MetadataService metadata;
  final ValueChanged<String> onTabChanged;
  final Future<bool> Function(String) onStateChanged;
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
  final Widget Function(double hPadding) buildTabContent;

  const SeriesDetailMobileLayout({
    super.key,
    required this.series,
    required this.title,
    required this.entry,
    required this.l10n,
    required this.isDataLoaded,
    required this.selectedTab,
    required this.metadata,
    required this.onTabChanged,
    required this.onStateChanged,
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
    required this.buildTabContent,
  });

  @override
  Widget build(BuildContext context) {
    const hPadding = 16.0;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(opacity: animation, child: child);
      },
      child: isDataLoaded
          ? Column(
              key: const ValueKey('mobile_content'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SeriesSegmentedControl(
                  selectedTab: selectedTab,
                  onTabChanged: onTabChanged,
                  horizontalPadding: hPadding,
                ),
                Divider(height: 1, thickness: 1, color: context.colors.border),
                SeriesTabSwipe(
                  selectedTab: selectedTab,
                  onTabChanged: onTabChanged,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (selectedTab == 'Info') ...[
                        const SizedBox(height: 22),
                        _infoBlock(hPadding),
                      ],
                      const SizedBox(height: 32),
                      buildTabContent(hPadding),
                    ],
                  ),
                ),
              ],
            )
          : Padding(
              key: const ValueKey('mobile_skeleton'),
              padding: const EdgeInsets.symmetric(horizontal: hPadding),
              child: const SeriesDetailSkeleton(),
            ),
    );
  }

  Widget _infoBlock(double hPadding) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueListenableBuilder<LibraryEntry?>(
            valueListenable: entry,
            builder: (context, current, _) => current == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(bottom: 22),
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
          ExternalRatingsSection(series: series),
          if (series.description.isNotEmpty) ...[
            SeriesSectionHeader(title: l10n.translate('description')),
            DescriptionSection(description: series.description),
            const SizedBox(height: 28),
          ],
          SeriesGenresSection(series: series, l10n: l10n, metadata: metadata),
          const SizedBox(height: 4),
          SeriesInformationCard(
            series: series,
            l10n: l10n,
            onAuthorTap: onAuthorTap,
            onPublisherTap: onPublisherTap,
          ),
        ],
      ),
    );
  }
}
