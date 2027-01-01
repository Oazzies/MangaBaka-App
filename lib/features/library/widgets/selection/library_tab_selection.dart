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
  final LibraryService _library;
  final LibraryListsService _listsService;
  late final LibrarySelectionController controller;
  List<LibraryEntry>? _seen;

  /// Opened on the first selection, so a Library that is never selected in watches no lists.
  LibraryListsController? _lists;

  LibraryTabSelection({
    required this.tabs,
    required LibraryService library,
    required LibraryListsService listsService,
  }) : _library = library,
       _listsService = listsService {
    controller = LibrarySelectionController(
      bulk: LibraryBulkService.forAccount(
        auth: () => library.auth,
        library: library,
      ),
      scopeOf: _scope,
      listCountsOf: (ids) => _lists?.listCountsOf(ids),
    )..addListener(_openLists);
    tabs.onScopeChanged = _onScope;
  }

  void _openLists() {
    if (_lists != null || !controller.isSelecting) return;
    _lists =
        LibraryListsController(
            service: _listsService,
            library: _library,
            watchEntries: false,
          )
          ..setEntries(tabs.entries)
          ..addListener(controller.listsChanged);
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
      _lists?.setEntries(entries);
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
    builder: (context, child) {
      // The tabs share one route, so back on another tab arrives here too.
      final isOpenTab = Visibility.of(context);
      return PopScope(
        canPop: !isOpenTab || canPop && !controller.isSelecting,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || !isOpenTab) return;
          controller.isSelecting ? controller.clear() : onPop();
        },
        child: child!,
      );
    },
    child: child,
  );

  Widget overlay(Widget child) => LibrarySelectionOverlay(
    selection: controller,
    onSelectAll: controller.selectAllShown,
    actions: (context) => switch (_lists) {
      null => const [],
      final lists => LibraryBulkActions(
        selection: controller,
        lists: lists,
      ).actions(context),
    },
    child: child,
  );

  void dispose() {
    tabs.onScopeChanged = null;
    controller
      ..removeListener(_openLists)
      ..dispose();
    _lists?.dispose();
  }
}
