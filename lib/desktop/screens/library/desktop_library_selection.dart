import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/controllers/library_selection_controller.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_filter_translator.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_service.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/widgets/selection/library_bulk_actions.dart';
import 'package:mangabaka_app/features/library/widgets/selection/library_selection_overlay.dart';
import 'package:mangabaka_app/features/lists/controllers/library_lists_controller.dart';
import 'package:mangabaka_app/features/lists/models/library_list.dart';
import 'package:mangabaka_app/features/lists/widgets/lists_selection_bar.dart';

typedef DesktopLibraryShown = ({
  List<LibraryEntry> entries,
  String? state,
  int? listId,
  String query,
  SearchFilters filters,
});

class DesktopLibrarySelection {
  final LibraryListsController lists;
  late final LibrarySelectionController controller;

  DesktopLibrarySelection({
    required this.lists,
    required LibraryService library,
    required DesktopLibraryShown? Function() shown,
  }) {
    controller = LibrarySelectionController(
      bulk: LibraryBulkService.forAccount(
        auth: () => library.auth,
        library: library,
      ),
      scopeOf: () => _scope(shown()),
      listCountsOf: lists.listCountsOf,
    );
    lists.addListener(controller.listsChanged);
  }

  static LibrarySelectionScope _scope(DesktopLibraryShown? shown) => (
    filter: shown == null
        ? null
        : LibraryBulkFilterTranslator.translate(
            query: shown.query,
            filters: shown.filters,
            contentPreferences: SettingsManager().contentPreferences,
            state: shown.state,
            listId: shown.listId,
          ),
    ids: [for (final e in shown?.entries ?? const []) e.series.id],
  );

  /// While selecting a tap toggles the series instead of opening it.
  bool tapSelects(String seriesId) {
    if (!controller.isSelecting) return false;
    controller.toggle(seriesId);
    return true;
  }

  Widget selectButton(LocalizationService l10n) => DesktopIconButton(
    key: const ValueKey('desktop_library_select'),
    icon: Icons.checklist_rounded,
    tooltip: l10n.translate('select'),
    onPressed: controller.begin,
  );

  double get gridInset =>
      controller.isSelecting ? LibrarySelectionOverlay.clearance + 8 : 0;

  Widget overlay({required Widget child, LibraryList? scoped}) =>
      LibrarySelectionOverlay(
        selection: controller,
        bottom: 8,
        onSelectAll: controller.selectAllShown,
        busy: scoped != null && lists.isBusy(scoped.id),
        actions: (context) => [
          if (scoped != null)
            SelectionAction(
              icon: Icons.playlist_remove_rounded,
              label: LocalizationService().translate('lists_remove_from_list'),
              destructive: true,
              onPressed: controller.count == 0
                  ? null
                  : () => _removeFrom(context, scoped),
            ),
          ...LibraryBulkActions(
            selection: controller,
            lists: lists,
          ).actions(context),
        ],
        child: child,
      );

  Future<void> _removeFrom(BuildContext context, LibraryList list) async {
    final l10n = LocalizationService();
    final ids = controller.selected.toList();
    final (failed, error) = await lists.setMembershipMany(
      list.id,
      ids,
      member: false,
    );
    if (failed == 0) controller.clear();
    if (!context.mounted) return;
    AppSnackBar.show(
      context,
      error != null
          ? l10n.translate(error)
          : l10n
                .translate('lists_removed_many')
                .replaceAll('{count}', '${ids.length}'),
      isError: error != null,
    );
  }

  void dispose() {
    lists.removeListener(controller.listsChanged);
    controller.dispose();
  }
}
