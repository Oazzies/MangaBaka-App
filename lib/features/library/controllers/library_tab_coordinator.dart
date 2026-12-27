import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/library/controllers/library_order_freeze.dart';
import 'package:mangabaka_app/features/library/controllers/library_filter_cache.dart';
import 'package:mangabaka_app/features/library/helpers/library_filter_helper.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';

/// Counts and tab choice share one filtered set, so a tab's badge matches what opening it shows.
class LibraryTabCoordinator {
  static final _logger = LoggingService.logger;

  final TabController controller;
  List<LibraryTabDefinition> _tabs;

  /// Each tab holds its rows in place while the user is on it.
  final Map<String, LibraryOrderFreeze> frozenOrders;
  int _shown;

  LibraryTabCoordinator({
    required this.controller,
    List<LibraryTabDefinition> tabs = LibraryScreenConstants.tabs,
    ValueListenable<LibrarySyncStatus>? sync,
  }) : _tabs = tabs,
       _shown = controller.index,
       frozenOrders = {
         for (final tab in LibraryScreenConstants.tabs)
           tab.key: LibraryOrderFreeze(sync: sync),
       };

  void dispose() {
    for (final order in frozenOrders.values) {
      order.dispose();
    }
  }

  /// Once a tab change settles, the tab left behind sorts afresh off screen.
  bool settleTab() {
    if (controller.indexIsChanging || controller.index == _shown) return false;
    frozenOrders[_tabs[_shown].key]!.thaw();
    _shown = controller.index;
    onScopeChanged?.call();
    return true;
  }

  /// Called whenever what the shown tab lists may have changed: entries, search, filters or tab.
  VoidCallback? onScopeChanged;

  void thawAll() {
    for (final order in frozenOrders.values) {
      order.thaw();
    }
  }

  String _query = '';
  SearchFilters _filters = SearchFilters();

  String get query => _query;
  SearchFilters get filters => _filters;

  List<LibraryEntry> _entries = const [];
  List<LibraryEntry> get entries => _entries;

  List<LibraryTabDefinition> get tabs => _tabs;

  String get currentKey => _tabs[controller.index].key;

  /// The open tab stays open, whatever place [tabs] gives it.
  void arrange(List<LibraryTabDefinition> tabs) {
    if (listEquals(tabs, _tabs)) return;
    final open = currentKey;
    _tabs = tabs;
    _shown = tabs.indexWhere((tab) => tab.key == open);
    controller.index = _shown;
  }

  void setEntries(List<LibraryEntry> entries) {
    _entries = entries;
    onScopeChanged?.call();
  }

  void setQuery(String query) {
    _query = query;
    onScopeChanged?.call();
  }

  void setFilters(SearchFilters filters) {
    _filters = filters;
    onScopeChanged?.call();
  }

  void reset() {
    _query = '';
    _filters = SearchFilters();
    onScopeChanged?.call();
  }

  final LibraryFilterCache _cache = LibraryFilterCache();

  LibraryFilterHelper filterFor(List<LibraryEntry> entries) => _cache.helperFor(
    entries: entries,
    query: _query,
    contentPreferences: SettingsManager().contentPreferences,
    filters: _filters,
    defaultSortBy: SettingsManager().librarySort,
  );

  /// Bucketed the way the tabs are, so a legacy state like `on_hold` counts where it shows.
  Map<String, int> countsFor(List<LibraryEntry> entries) =>
      filterFor(entries).countsByTab();

  void autoSwitch() {
    if (_query.isEmpty && _filters.isEmpty) return;
    // Mid-swipe the index is in flux; moving it again would fight the gesture.
    if (controller.indexIsChanging) return;

    final helper = filterFor(_entries);
    final tabs = _tabs;
    if (helper.getByTab(currentKey).isNotEmpty) return;

    _logger.info(
      'Current tab ($currentKey) is empty while searching. '
      'Looking for other tabs...',
    );
    for (var i = 0; i < tabs.length; i++) {
      if (helper.getByTab(tabs[i].key).isEmpty) continue;
      _logger.info('Auto-switching to tab: ${tabs[i].key} (index $i)');
      controller.animateTo(i);
      return;
    }
  }
}
