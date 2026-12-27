import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';

/// The Library's statuses in the order the user put them.
abstract final class LibraryTabOrder {
  static const List<LibraryTabDefinition> initial = LibraryScreenConstants.tabs;

  static List<LibraryTabDefinition> get stored =>
      of(SettingsManager().libraryTabOrder);

  /// A status that was never placed stands after the one that precedes it by default.
  static List<LibraryTabDefinition> of(Iterable<String> keys) {
    final byKey = {for (final tab in initial) tab.key: tab};
    final order = [for (final key in keys.toSet()) ?byKey[key]];
    for (final (i, tab) in initial.indexed) {
      if (order.contains(tab)) continue;
      order.insert(i == 0 ? 0 : order.indexOf(initial[i - 1]) + 1, tab);
    }
    return order;
  }

  static bool isInitial(List<LibraryTabDefinition> order) =>
      listEquals(order, initial);

  static List<LibraryTabDefinition> moved(
    List<LibraryTabDefinition> order,
    int from,
    int to,
  ) {
    final next = [...order];
    next.insert(to, next.removeAt(from));
    return next;
  }

  static Future<void> store(List<LibraryTabDefinition> order) =>
      SettingsManager().setLibraryTabOrder(
        isInitial(order) ? const [] : [for (final tab in order) tab.key],
      );
}
