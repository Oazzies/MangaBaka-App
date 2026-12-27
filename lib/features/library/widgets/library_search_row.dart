import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/library/widgets/library_content_width.dart';
import 'package:mangabaka_app/features/library/widgets/library_tab_bar.dart';

/// Gives the search field the visible edges of the series above or below it.
class LibrarySearchRow extends StatelessWidget {
  final Widget search;

  /// What an app bar around this row keeps free at the sides of the screen.
  final EdgeInsets safeArea;

  const LibrarySearchRow({
    super.key,
    required this.search,
    this.safeArea = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) => DerivedLayoutBuilder<EdgeInsets>(
    derive: (constraints) =>
        LibraryContentWidth.edges(constraints.maxWidth, safeArea: safeArea),
    builder: (context, edges) => Padding(padding: edges, child: search),
  );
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
