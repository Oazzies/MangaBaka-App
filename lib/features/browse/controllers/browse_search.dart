import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/search/placed_search.dart';

class BrowseSearch extends PlacedSearch {
  BrowseSearch({
    super.text,
    required bool Function() isSearching,
    required this.onExit,
  }) : _isSearching = isSearching {
    _hasText = text.text.isNotEmpty;
    text.addListener(_onText);
  }

  final bool Function() _isSearching;
  final VoidCallback onExit;

  bool _onDesktop = false;
  bool _hasText = false;

  /// The first letter and the last one gone decide what back does.
  void _onText() {
    if (text.text.isNotEmpty == _hasText) return;
    _hasText = !_hasText;
    notifyListeners();
  }

  /// The desktop pages have a place of their own for the field, so there it opens from its icon.
  set onDesktop(bool value) {
    if (value == _onDesktop) return;
    _onDesktop = value;
    followPosition();
  }

  @override
  SearchBarPosition get position => _onDesktop
      ? SearchBarPosition.icon
      : SettingsManager().browseSearchPosition;

  @override
  bool get isInUse => text.text.isNotEmpty || _isSearching();

  void exit() {
    close();
    onExit();
    notifyListeners();
  }

  @override
  void dispose() {
    text.removeListener(_onText);
    super.dispose();
  }
}
