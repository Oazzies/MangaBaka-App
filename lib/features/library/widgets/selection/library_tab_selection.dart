import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/controllers/library_selection_controller.dart';
import 'package:mangabaka_app/features/library/controllers/library_tab_coordinator.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_filter_translator.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_service.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/widgets/selection/library_bulk_actions.dart';
import 'package:mangabaka_app/features/library/widgets/selection/library_selection_overlay.dart';
import 'package:mangabaka_app/features/lists/controllers/library_lists_controller.dart';
import 'package:mangabaka_app/features/lists/services/library_lists_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart' as api;

/// Selection on the phone Library tabs: the shown tab is the scope "Select all" counts.
class LibraryTabSelection {
  final LibraryTabCoordinator tabs;
  final LibraryListsController lists;
  late final LibrarySelectionController controller;
  List<LibraryEntry>? _seen;

  LibraryTabSelection({
    required this.tabs,
    required LibraryService library,
    required LibraryListsService listsService,
  }) : lists = LibraryListsController(
         service: listsService,
         library: library,
         watchEntries: false,
       ) {
    controller = LibrarySelectionController(
      bulk: LibraryBulkService.forAccount(
        auth: () => library.auth,
        library: library,
      ),
      scopeOf: _scope,
    );
    tabs.onScopeChanged = _onScope;
  }

  LibrarySelectionScope _scope() {
    final tab = tabs.currentKey;
    final shown = tabs.filterFor(tabs.entries).getByTab(tab);
    return (
      filter: LibraryBulkFilterTranslator.translate(
        query: tabs.query,
        filters: tabs.filters,
        contentPreferences: SettingsManager().contentPreferences,
        state: tab,
      ),
      ids: [for (final e in shown) e.series.id],
    );
  }

  void _onScope() {
    final entries = tabs.entries;
    if (!identical(entries, _seen)) {
      _seen = entries;
      lists.setEntries(entries);
      controller.retain({for (final e in entries) e.series.id});
    }
    controller.scopeChanged();
  }

  void Function(api.Series) tapOr(void Function(api.Series) open) =>
      (series) =>
          controller.isSelecting ? controller.toggle(series.id) : open(series);

  /// Back leaves the selection before it leaves anything else.
  Widget popScope({
    required bool canPop,
    required VoidCallback onPop,
    required Widget child,
  }) => ListenableBuilder(
    listenable: controller,
    builder: (context, child) => PopScope(
      canPop: canPop && !controller.isSelecting,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        controller.isSelecting ? controller.clear() : onPop();
      },
      child: child!,
    ),
    child: child,
  );

  Widget overlay(Widget child) => LibrarySelectionOverlay(
    selection: controller,
    actions: LibraryBulkActions(selection: controller, lists: lists).actions,
    child: child,
  );

  void dispose() {
    tabs.onScopeChanged = null;
    controller.dispose();
    lists.dispose();
  }
}
