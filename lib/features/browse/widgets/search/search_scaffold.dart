import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_search.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_unfold.dart';

part 'search_scaffold_bar_part.dart';

/// A page with a title and a search field, which stands where the user keeps Browse's search bar.
class SearchScaffold extends StatelessWidget {
  final BrowseSearch search;

  /// [onBack] leaves the search; null while there is nothing to leave, and on a page with its field
  /// always in view: the page's own way back would stand right next to it.
  final Widget Function(BuildContext context, VoidCallback? onBack) field;

  final String title;
  final double titleSize;

  /// What the page is limited to, such as a format.
  final String? subtitle;

  /// False for a tab: it has no way back, and its icon stands on the left.
  final bool isPage;

  final List<Widget> actions;

  /// Kept free at the end of the bar, for the desktop window controls.
  final double clearance;

  /// How wide [body] gets, so the field can share its edges.
  final double maxWidth;
  final double margin;
  final Widget body;
  final Widget? backToTop;

  static const double searchHeight = 60;

  static const double _anEntry = 40;
  static const double _minHeightWithTitle =
      kToolbarHeight + _anEntry + searchHeight;

  const SearchScaffold({
    super.key,
    required this.search,
    required this.field,
    required this.title,
    this.titleSize = 17,
    this.subtitle,
    this.isPage = true,
    this.actions = const [],
    this.clearance = 4,
    this.maxWidth = 800,
    this.margin = 12,
    required this.body,
    this.backToTop,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      search,
      SettingsManager(),
      LocalizationService(),
    ]),
    builder: (context, _) {
      final atBottom = search.position == SearchBarPosition.bottom;
      final keyboard = MediaQuery.viewInsetsOf(context).bottom;
      final top = MediaQuery.paddingOf(context).top;
      final isLandscape =
          // layout-ok: as the Library places its field, until both follow WidthClass
          MediaQuery.orientationOf(context) == Orientation.landscape;
      return DerivedLayoutBuilder<bool>(
        // With its field at the bottom the keyboard can leave less than the title and an entry need.
        derive: (constraints) =>
            atBottom &&
            constraints.maxHeight - keyboard - top < _minHeightWithTitle,
        builder: (context, withoutTitle) => Scaffold(
          backgroundColor: context.colors.background,
          appBar: _SearchScaffoldBar(
            page: this,
            field: atBottom || !search.isShown ? null : _field(context),
            isLandscape: isLandscape,
            withoutTitle: withoutTitle,
          ),
          body: Column(
            children: [
              Expanded(child: body),
              if (atBottom)
                SafeArea(
                  top: false,
                  child: SizedBox(
                    height: searchHeight,
                    child: Center(
                      child: _SearchRow(page: this, child: _field(context)),
                    ),
                  ),
                ),
            ],
          ),
          floatingActionButton: switch (backToTop) {
            final button? when atBottom => Padding(
              padding: const EdgeInsets.only(bottom: searchHeight),
              child: button,
            ),
            final button => button,
          },
        ),
      );
    },
  );

  Widget _field(BuildContext context) => KeyedSubtree(
    key: search.fieldKey,
    child: field(
      context,
      search.isActive && (!isPage || search.hides) ? search.exit : null,
    ),
  );
}

class _SearchRow extends StatelessWidget {
  final SearchScaffold page;
  final Widget child;

  const _SearchRow({required this.page, required this.child});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: page.maxWidth),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: page.margin),
      child: child,
    ),
  );
}
