import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/widgets/library_content_width.dart';
import 'package:mangabaka_app/features/library/widgets/library_tab_bar.dart';

/// Gives the search field the visible edges of the series above or below it.
class LibrarySearchRow extends StatelessWidget {
  final Widget search;

  const LibrarySearchRow({super.key, required this.search});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsManager();
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: LibraryContentWidth.max(settings),
        ),
        child: Padding(
          padding: LibraryContentWidth.insets(settings),
          child: search,
        ),
      ),
    );
  }
}

/// The search field under the entries, resting on the navigation bar or on the keyboard.
class LibraryBottomSearch extends StatelessWidget {
  final Widget search;

  static const double height = 60;

  static const double _anEntry = 40;
  static const double minHeightWithTitle =
      kToolbarHeight + LibraryTabBar.height + _anEntry + height;

  const LibraryBottomSearch({super.key, required this.search});

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    left: false,
    right: false,
    child: SizedBox(
      height: height,
      child: Center(child: LibrarySearchRow(search: search)),
    ),
  );
}
