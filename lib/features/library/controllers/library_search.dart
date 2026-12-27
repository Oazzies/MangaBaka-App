import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/search/placed_search.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/controllers/library_tab_coordinator.dart';

/// The search over the Library tabs, wherever the user keeps its field.
class LibrarySearch extends PlacedSearch {
  LibrarySearch(this._tabs);

  final LibraryTabCoordinator _tabs;

  String get query => _tabs.query;
  SearchFilters get filters => _tabs.filters;

  @override
  SearchBarPosition get position => SettingsManager().librarySearchPosition;

  @override
  bool get isInUse => query.isNotEmpty;

  void setQuery(String value) {
    _tabs
      ..setQuery(value)
      ..autoSwitch();
    notifyListeners();
  }

  void setFilters(SearchFilters value) {
    _tabs
      ..setFilters(value)
      ..autoSwitch();
    notifyListeners();
  }

  /// Filters stay where the field does: their chips say so, and clear them one by one. Behind the
  /// icon there would be no way back to them, so there they go too.
  void exit() {
    close();
    hides ? _tabs.reset() : _tabs.setQuery('');
    notifyListeners();
  }
}
