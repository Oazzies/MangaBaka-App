import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/search/ghost_text_editing_controller.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/library/controllers/library_tab_coordinator.dart';

/// The search over the Library tabs, wherever the user keeps its field.
class LibrarySearch extends ChangeNotifier {
  LibrarySearch(this._tabs) {
    focus.addListener(notifyListeners);
    SettingsManager().addListener(_followPosition);
  }

  final LibraryTabCoordinator _tabs;
  final GhostTextEditingController text = GhostTextEditingController();
  final FocusNode focus = FocusNode();

  bool _opened = false;

  String get query => _tabs.query;
  SearchFilters get filters => _tabs.filters;

  LibrarySearchPosition get position => SettingsManager().librarySearchPosition;
  bool get _hides => position == LibrarySearchPosition.icon;

  /// False only while the field hides behind its icon.
  bool get isShown => !_hides || _opened;

  /// Back leaves the search before it leaves the Library.
  bool get isActive =>
      focus.hasFocus || query.isNotEmpty || (_hides && _opened);

  /// A search in progress stays open when its field moves behind the icon.
  void _followPosition() => _opened = _hides && (_opened || query.isNotEmpty);

  void open() {
    _opened = _hides;
    notifyListeners();
    focus.requestFocus();
  }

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
    focus.unfocus();
    text
      ..clearGhost()
      ..clear();
    _opened = false;
    _hides ? _tabs.reset() : _tabs.setQuery('');
    notifyListeners();
  }

  @override
  void dispose() {
    SettingsManager().removeListener(_followPosition);
    focus
      ..removeListener(notifyListeners)
      ..dispose();
    text.dispose();
    super.dispose();
  }
}
