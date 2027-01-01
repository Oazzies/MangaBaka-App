import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/activity/screens/series_history_screen.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/lists/widgets/series_lists_sheet.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/widgets/library_state_change.dart';
import 'package:mangabaka_app/features/series/widgets/layouts/series_detail_mobile_layout.dart';
import 'package:mangabaka_app/features/series/widgets/layouts/series_detail_wide_layout.dart';
import 'package:mangabaka_app/features/series/widgets/series_detail_app_bar.dart';
import 'package:mangabaka_app/features/series/widgets/series_detail_error_banner.dart';
import 'package:mangabaka_app/features/series/widgets/series_detail_tab_content.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';

class SeriesDetailBody extends StatelessWidget {
  /// Passed whole, not as a dozen fields: it changes as a unit on every fetch.
  final SeriesDetailScreenState state;

  final ValueListenable<LibraryEntry?> entry;
  final SettingsManager settings;
  final LocalizationService l10n;

  final bool embedded;

  final Widget? rightRail;

  final VoidCallback onRetry;
  final ValueChanged<String> onTabChanged;
  final ValueChanged<String> onAuthorTap;
  final ValueChanged<String> onPublisherTap;

  static const double _tabletBreakpoint = 600;
  static const double wideBreakpoint = 900;

  static const double _maxContentWidth = 1400;

  const SeriesDetailBody({
    super.key,
    required this.state,
    required this.entry,
    required this.settings,
    required this.l10n,
    this.embedded = false,
    this.rightRail,
    required this.onRetry,
    required this.onTabChanged,
    required this.onAuthorTap,
    required this.onPublisherTap,
  });

  @override
  Widget build(BuildContext context) {
    // Not the window width: on desktop the page sits beside the sidebar.
    return LayoutBuilder(
      builder: (context, constraints) => _build(context, constraints.maxWidth),
    );
  }

  Widget _build(BuildContext context, double width) {
    final isWide = width > wideBreakpoint;
    final isTablet = width > _tabletBreakpoint && width <= wideBreakpoint;

    // Most entrances hand over a full Series, so the skeleton only covers a bare reference.
    final series = state.fullSeries ?? state.series;
    final hasInitialContent =
        series.description.isNotEmpty || series.genres.isNotEmpty;
    final isLoaded = state.isDataLoaded || hasInitialContent;

    return Actions(
      actions: <Type, Action<Intent>>{
        RefreshIntent: CallbackAction<RefreshIntent>(
          onInvoke: (_) {
            onRetry();
            return null;
          },
        ),
      },
      child: RepaintBoundary(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            ValueListenableBuilder<LibraryEntry?>(
              valueListenable: entry,
              builder: (context, current, _) => SeriesDetailAppBar(
                series: series,
                title: series.getDisplayTitle(settings.defaultTitleLanguage),
                entry: current,
                isWide: isWide || isTablet,
                embedded: embedded,
                horizontalPadding: isWide ? 40.0 : 16.0,
                onBack: () => Navigator.pop(context),
                onShare: (anchor) => state.shareLink(anchor: anchor),
                onDelete: state.showDeleteConfirmationDialog,
                onCopy: state.copyToClipboard,
              ),
            ),
            if (state.fetchError)
              SeriesDetailErrorBanner(error: state.lastError, onRetry: onRetry),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                  child: _layout(
                    context: context,
                    series: series,
                    isLoaded: isLoaded,
                    isWide: isWide,
                  ),
                ),
              ),
            ),
            // Clears the floating action button.
            const SliverToBoxAdapter(child: SizedBox(height: 80)),
          ],
        ),
      ),
    );
  }

  Widget _layout({
    required BuildContext context,
    required Series series,
    required bool isLoaded,
    required bool isWide,
  }) {
    final title = series.getDisplayTitle(settings.defaultTitleLanguage);
    final id = state.librarySeriesId;

    final library = state.libraryService;
    Future<bool> changeState(String value) => changeLibraryState(
      context,
      library: library,
      libraryId: id,
      series: series,
      entry: entry.value,
      state: value,
    );

    // Read at tap time: the entry changes without this layout rebuilding.
    void withEntry(void Function(LibraryEntry) action) {
      final current = entry.value;
      if (current != null) action(current);
    }

    void updateChapter() =>
        withEntry((e) => state.showUpdateProgressDialog(e, isChapter: true));
    void updateVolume() =>
        withEntry((e) => state.showUpdateProgressDialog(e, isChapter: false));
    void updateRating() => withEntry(state.showUpdateRatingDialog);
    void updateNote() => withEntry(state.showUpdateNoteDialog);
    void editLists() => showSeriesListsSheet(
      context,
      service: state.listsService,
      library: library,
      series: series,
    );
    void openHistory() =>
        SeriesHistoryScreen.open(context, seriesId: id, seriesTitle: title);

    Widget tabContent({
      required double hPadding,
      bool isWide = false,
      bool wideRightPaddingOnly = false,
    }) => ValueListenableBuilder<LibraryEntry?>(
      valueListenable: entry,
      builder: (context, current, _) => SeriesDetailTabContent(
        series: series,
        entry: current,
        l10n: l10n,
        selectedTab: state.selectedTab,
        covers: state.covers,
        related: state.related,
        similar: state.similar,
        readersAlsoLike: state.readersAlsoLike,
        news: state.news,
        collections: state.collections,
        works: state.works,
        enrichedLinks: state.enrichedLinks,
        tabErrors: state.tabErrors,
        onRetryTab: state.fetchTabData,
        deps: state.listDeps,
        metadata: state.metadata,
        stackService: state.stackService,
        stackStatus: state.stackStatus,
        isWide: isWide,
        hPadding: hPadding,
        wideRightPaddingOnly: wideRightPaddingOnly,
      ),
    );

    if (isWide) {
      return SeriesDetailWideLayout(
        series: series,
        title: title,
        entry: entry,
        l10n: l10n,
        isDataLoaded: isLoaded,
        selectedTab: state.selectedTab,
        onAuthorTap: onAuthorTap,
        onPublisherTap: onPublisherTap,
        onTabChanged: onTabChanged,
        onStateChanged: changeState,
        isLoggedIn: state.isLoggedIn,
        metadata: state.metadata,
        isAdding: state.isAdding,
        onAdd: state.addSeriesToLibrary,
        onUpdateChapter: updateChapter,
        onUpdateVolume: updateVolume,
        onUpdatePriority: state.updatePriority,
        onUpdateRating: updateRating,
        onUpdateNote: updateNote,
        listsService: state.listsService,
        onEditLists: editLists,
        onOpenHistory: openHistory,
        reminders: state.reminders,
        rightRail: rightRail,
        buildTabContent:
            (hPadding, {isWide = false, wideRightPaddingOnly = false}) =>
                tabContent(
                  hPadding: hPadding,
                  isWide: isWide,
                  wideRightPaddingOnly: wideRightPaddingOnly,
                ),
      );
    }

    return SeriesDetailMobileLayout(
      series: series,
      title: title,
      entry: entry,
      l10n: l10n,
      isDataLoaded: isLoaded,
      selectedTab: state.selectedTab,
      metadata: state.metadata,
      onTabChanged: onTabChanged,
      onStateChanged: changeState,
      onUpdateChapter: updateChapter,
      onUpdateVolume: updateVolume,
      onUpdatePriority: state.updatePriority,
      onUpdateRating: updateRating,
      onUpdateNote: updateNote,
      listsService: state.listsService,
      onEditLists: editLists,
      onOpenHistory: openHistory,
      reminders: state.reminders,
      onAuthorTap: onAuthorTap,
      onPublisherTap: onPublisherTap,
      buildTabContent: (hPadding) => tabContent(hPadding: hPadding),
    );
  }
}
