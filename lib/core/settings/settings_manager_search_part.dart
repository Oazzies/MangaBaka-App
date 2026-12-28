part of 'settings_manager.dart';

extension SearchSettings on SettingsManager {
  SearchBarPosition get librarySearchPosition => _s.librarySearchPosition.value;
  Future<void> setLibrarySearchPosition(SearchBarPosition position) =>
      _apply(_s.librarySearchPosition, position);

  SearchBarPosition get browseSearchPosition => _s.browseSearchPosition.value;
  Future<void> setBrowseSearchPosition(SearchBarPosition position) =>
      _apply(_s.browseSearchPosition, position);

  BrowseFormat get browseFormat => _s.browseFormat.value;
  Future<void> setBrowseFormat(BrowseFormat format) =>
      _apply(_s.browseFormat, format);

  List<String> get recentSearches => _s.recentSearches.value;
  Future<void> setRecentSearches(List<String> searches) =>
      _apply(_s.recentSearches, searches);
}
