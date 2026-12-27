import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/library/controllers/library_selection_controller.dart';
import 'package:mangabaka_app/features/library/widgets/selection/library_selection_overlay.dart';
import 'package:mangabaka_app/features/library/controllers/library_order_freeze.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/helpers/library_filter_helper.dart';
import 'package:mangabaka_app/features/library/widgets/library_grid_list.dart';
import 'package:mangabaka_app/features/profile/widgets/login/mb_login_prompt.dart';
import 'package:mangabaka_app/features/series/widgets/series_list_skeleton.dart';
import 'package:mangabaka_app/features/series/models/series.dart' as api;
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/core/widgets/design/mb_refresh_indicator.dart';

class LibraryBody extends StatelessWidget {
  final bool loggedIn;
  final Stream<List<LibraryEntry>>? entriesStream;
  final LibraryFilterHelper Function(List<LibraryEntry> entries) filterFor;
  final Map<String, LibraryOrderFreeze> frozenOrders;
  final TabController tabController;
  final List<LibraryTabDefinition> tabs;
  final Map<String, ScrollController> scrollControllers;
  final RefreshCallback onRefresh;
  final VoidCallback onLogin;
  final Function(api.Series) onItemTap;
  final SeriesListDeps deps;
  final LibrarySelectionController? selection;

  const LibraryBody({
    super.key,
    required this.loggedIn,
    required this.entriesStream,
    required this.filterFor,
    this.frozenOrders = const {},
    required this.tabController,
    this.tabs = LibraryScreenConstants.tabs,
    required this.scrollControllers,
    required this.onRefresh,
    required this.onLogin,
    required this.onItemTap,
    required this.deps,
    this.selection,
  });

  Widget _buildErrorState(
    BuildContext context,
    LocalizationService l10n,
    Object error,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: context.colors.error,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              ErrorMessages.describe(error, l10n),
              style: AppTypography.sans(color: context.colors.error),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyLibraryState(
    BuildContext context,
    LocalizationService l10n,
  ) {
    return MbRefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.library_books_outlined,
                    size: 48,
                    color: context.colors.textMuted,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.translate('empty_library'),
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    if (!loggedIn) {
      return MBLoginPrompt(
        onLogin: onLogin,
        message: l10n.translate('login_prompt_library'),
      );
    }

    if (entriesStream == null) {
      return const Center(child: MbSpinner());
    }

    return StreamBuilder<List<LibraryEntry>>(
      stream: entriesStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          final settings = SettingsManager();
          final isGrid = settings.resolvedLibraryListStyle.isGrid;
          return SeriesListSkeleton(isGrid: isGrid);
        }

        if (snapshot.hasError) {
          return _buildErrorState(context, l10n, snapshot.error!);
        }

        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return _buildEmptyLibraryState(context, l10n);
        }

        final filterHelper = filterFor(snapshot.data!);

        return TabBarView(
          // Another order puts another tab on each page, so the pages start over.
          key: ValueKey(tabs.map((tab) => tab.key).join()),
          controller: tabController,
          children: tabs.map((tab) {
            final items = filterHelper.getByTab(
              tab.key,
              frozen: frozenOrders[tab.key],
            );
            final selection = this.selection;
            Widget grid() => LibraryGridList(
              items: items,
              tabKey: tab.key,
              scrollController: scrollControllers[tab.key]!,
              onRefresh: onRefresh,
              onItemTap: onItemTap,
              deps: deps,
              selectedIds: selection?.selected ?? const {},
              selecting: selection?.isSelecting,
              bottomInset: selection?.isSelecting ?? false
                  ? LibrarySelectionOverlay.clearance
                  : 0,
              onItemLongPress: selection == null
                  ? null
                  : (s) => selection.toggle(s.id),
            );
            if (selection == null) return grid();
            return ListenableBuilder(
              listenable: selection,
              builder: (context, _) => grid(),
            );
          }).toList(),
        );
      },
    );
  }
}
