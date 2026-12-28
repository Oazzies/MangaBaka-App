import 'package:mangabaka_app/core/settings/settings_manager.dart';

abstract final class RecentSearches {
  static const int maxKept = 8;

  static void add(String query) {
    final text = query.trim();
    if (text.isEmpty) return;
    SettingsManager().setRecentSearches(
      [text, ..._without(text)].take(maxKept).toList(),
    );
  }

  static void remove(String query) =>
      SettingsManager().setRecentSearches(_without(query));

  static void clear() => SettingsManager().setRecentSearches(const []);

  static List<String> _without(String query) => [
    for (final search in SettingsManager().recentSearches)
      if (search.toLowerCase() != query.toLowerCase()) search,
  ];
}
