part of 'search_scaffold.dart';

/// Above the content the field gets a row of its own, except on a screen on its side: there it
/// stands in the title's row, so the content keeps its height. Out of its icon it takes the bar.
class _SearchScaffoldBar extends StatelessWidget
    implements PreferredSizeWidget {
  final SearchScaffold page;

  /// Null while the field is behind its icon or at the bottom.
  final Widget? field;
  final bool isLandscape;
  final bool withoutTitle;

  static const double _maxFieldWidth = 800;
  static const double _maxTitleWidth = 260;

  const _SearchScaffoldBar({
    required this.page,
    required this.field,
    required this.isLandscape,
    required this.withoutTitle,
  });

  bool get _hides => page.search.hides;
  bool get _hasSearchRow => field != null && !_hides && !isLandscape;

  /// On a tab the field in the title's row stands over the content, and shares its edges.
  bool get _isOverContent => field != null && isLandscape && !page.isPage;

  @override
  Size get preferredSize => Size.fromHeight(
    (withoutTitle ? 0 : kToolbarHeight) +
        (_hasSearchRow ? SearchScaffold.searchHeight : 0),
  );

  @override
  Widget build(BuildContext context) {
    final field = this.field;
    if (withoutTitle) {
      return AppBar(automaticallyImplyLeading: false, toolbarHeight: 0);
    }
    if (field != null && _hides) return _opened(field);

    final color = context.colors.text;
    return AppBar(
      centerTitle: true,
      automaticallyImplyLeading: false,
      titleSpacing: _isOverContent ? page.margin : null,
      leading: page.isPage
          ? IconButton(
              tooltip: LocalizationService().translate('back'),
              icon: Icon(Icons.arrow_back_rounded, color: color),
              // Past the search: the field has its own way back.
              onPressed: () => Navigator.of(context).pop(),
            )
          : _hides
          ? _searchIcon(color)
          : null,
      title: field != null && isLandscape ? _titleBeside(field) : _title(color),
      actions: [
        ...page.actions,
        if (page.isPage && _hides) _searchIcon(color),
        if (!_isOverContent) SizedBox(width: page.clearance),
      ],
      bottom: _hasSearchRow
          ? PreferredSize(
              preferredSize: const Size.fromHeight(SearchScaffold.searchHeight),
              child: Container(
                height: SearchScaffold.searchHeight,
                padding: const EdgeInsets.only(top: 4, bottom: 6),
                alignment: Alignment.center,
                child: _SearchRow(page: page, child: field!),
              ),
            )
          : null,
    );
  }

  Widget _opened(Widget field) => AppBar(
    // The field has its own back button, which also clears the search.
    automaticallyImplyLeading: false,
    centerTitle: true,
    titleSpacing: page.margin,
    title: Padding(
      padding: EdgeInsets.only(right: page.clearance - 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxFieldWidth),
        child: SearchUnfold(fromLeft: !page.isPage, child: field),
      ),
    ),
  );

  Widget _searchIcon(Color color) => IconButton(
    key: const ValueKey('section_search'),
    tooltip: LocalizationService().translate('search'),
    icon: Icon(Icons.search, color: color),
    onPressed: page.search.open,
  );

  /// A tab says in the navigation bar where you are, a page only in its title.
  Widget _titleBeside(Widget field) {
    if (!page.isPage) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxWidth: page.maxWidth - 2 * page.margin),
        child: field,
      );
    }
    return Builder(
      builder: (context) => Row(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxTitleWidth),
            child: _title(context.colors.text),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxFieldWidth),
                child: field,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _title(Color color) {
    final title = Text(
      page.title.toUpperCase(),
      overflow: TextOverflow.ellipsis,
      style: AppTypography.display(color: color, fontSize: page.titleSize),
    );
    final subtitle = page.subtitle;
    if (subtitle == null) return title;
    return Builder(
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          title,
          Text(
            subtitle,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 12,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
