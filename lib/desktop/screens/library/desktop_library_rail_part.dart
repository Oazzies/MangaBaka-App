part of 'desktop_library_screen.dart';

class _DesktopLibraryToolbar extends StatelessWidget {
  final FocusNode searchFocus;
  final LibrarySession session;
  final SearchFilters filters;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<AutocompleteSeriesResult> onResultSelected;
  final ValueChanged<SearchFilters> onFiltersChanged;

  const _DesktopLibraryToolbar({
    required this.searchFocus,
    required this.session,
    required this.filters,
    required this.onQueryChanged,
    required this.onResultSelected,
    required this.onFiltersChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DesktopTokens.pagePadding,
        0,
        DesktopTokens.pagePadding,
        12,
      ),
      child: BesideOrBelow(
        minBodyWidth: 280,
        body: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: LibrarySearchBar(
            focusNode: searchFocus,
            entriesStream: session.entriesStream,
            genreLabel: getIt<MetadataService>().getGenreLabel,
            onChanged: onQueryChanged,
            onResultSelected: onResultSelected,
            initialFilters: filters,
            showFilterButton: false,
          ),
        ),
        trailing: Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DesktopSortMenu(
              filters: filters,
              onChanged: onFiltersChanged,
              library: true,
            ),
            const DesktopListStyleToggle(scope: DesktopListScope.library),
          ],
        ),
      ),
    );
  }
}

extension on LibraryFilterHelper {
  List<LibraryEntry> getByTabOrAll(String key) =>
      key == DesktopLibraryScreenState.allKey
      ? getFilteredAndSorted()
      : getByTab(key);
}

class _DesktopLibraryGrid extends StatelessWidget {
  final LibraryFilterHelper? helper;
  final String status;

  /// Each list scope and status remembers its own scroll offset in [PageStorage].
  final String storageKey;
  final ScrollController scrollController;
  final Future<void> Function() onRefresh;
  final void Function(api.Series) onItemTap;
  final SeriesListDeps deps;
  final DesktopLibrarySelection selection;

  /// Shown instead of the empty-library state while a list scopes the page.
  final Widget? emptyScope;

  const _DesktopLibraryGrid({
    required this.helper,
    required this.status,
    required this.storageKey,
    required this.scrollController,
    required this.onRefresh,
    required this.onItemTap,
    required this.deps,
    required this.selection,
    this.emptyScope,
  });

  @override
  Widget build(BuildContext context) {
    if (helper == null) {
      return SeriesListSkeleton(
        isGrid: SettingsManager().resolvedLibraryListStyle.isGrid,
      );
    }
    if (helper!.allEntries.isEmpty) {
      if (emptyScope != null) return emptyScope!;
      return DesktopEmptyState(
        icon: Icons.library_books_outlined,
        message: LocalizationService().translate('empty_library'),
      );
    }

    final items = helper!.getByTabOrAll(status);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: DesktopTokens.pagePadding - 12,
      ),
      child: ListenableBuilder(
        listenable: selection.controller,
        builder: (context, _) => LibraryGridList(
          key: PageStorageKey<String>('desktop_library_$storageKey'),
          items: items,
          tabKey: status,
          scrollController: scrollController,
          onRefresh: onRefresh,
          onItemTap: onItemTap,
          deps: deps,
          selectedIds: selection.controller.selected,
          selecting: selection.controller.isSelecting,
          bottomInset: selection.gridInset,
          onItemLongPress: (s) => selection.controller.toggle(s.id),
        ),
      ),
    );
  }
}
