import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/series/controllers/series_filter_drawer_controller.dart';

/// Only the chips that show a selection rebuild when the drawer changes, not the whole page.
class SeriesFilterScope
    extends InheritedNotifier<SeriesFilterDrawerController> {
  const SeriesFilterScope({
    super.key,
    required SeriesFilterDrawerController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Null while the drawer is closed.
  static SearchFilters? filtersOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<SeriesFilterScope>()
      ?.notifier
      ?.filters;

  /// For callbacks, which must not register a dependency.
  static SearchFilters? readFilters(BuildContext context) => context
      .getInheritedWidgetOfExactType<SeriesFilterScope>()
      ?.notifier
      ?.filters;
}
