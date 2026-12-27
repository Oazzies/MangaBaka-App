part of 'desktop_library_screen.dart';

/// A list picked in the side panel scopes the whole page: statuses, search and grid.
mixin _DesktopLibraryListsScope on State<DesktopLibraryScreen> {
  late final LibraryListsController lists = LibraryListsController(
    service: getIt<LibraryListsService>(),
    library: getIt<LibraryService>(),
    watchEntries: false,
  );
  late final LibraryListFlows listFlows = LibraryListFlows(
    lists,
    search: getIt<SeriesSearchService>(),
    auth: getIt<ProfileAuthService>(),
  );
  int? listScope;
  late final DesktopLibrarySelection selection = DesktopLibrarySelection(
    lists: lists,
    library: getIt<LibraryService>(),
    shown: selectionShown,
  );

  DesktopLibraryShown? selectionShown();

  LibraryList? get scopedList =>
      listScope == null ? null : lists.byId(listScope!);

  void initLists() {
    lists.addListener(_onListsChanged);
    if (getIt<ProfileAuthService>().isLoggedIn) lists.refresh();
  }

  void disposeLists() {
    lists.removeListener(_onListsChanged);
    selection.dispose();
    lists.dispose();
  }

  void _onListsChanged() {
    if (!mounted) return;
    final scope = listScope;
    if (scope != null) {
      if (lists.isLoaded && lists.byId(scope) == null) return scopeTo(null);
      selection.controller.retain({
        for (final e in lists.entriesOn(scope)) e.series.id,
      });
    }
    setState(() {});
    selection.controller.scopeChanged();
  }

  List<LibraryEntry> scopedEntries(List<LibraryEntry> entries) =>
      listScope == null ? entries : lists.entriesOn(listScope!);

  /// The owner shows every status: a list spans them all.
  void didScopeToList();

  void scopeTo(int? id) {
    selection.controller.clear();
    setState(() {
      listScope = id;
      if (id != null) didScopeToList();
    });
  }

  Future<void> openListsPage() => Navigator.of(context).push(
    AppTransitions.fade(
      DesktopListsPage(
        lists: lists,
        flows: listFlows,
        onOpenList: (id) {
          Navigator.of(context).maybePop();
          scopeTo(id);
        },
      ),
    ),
  );

  Future<void> createList() async {
    final created = await listFlows.create(context);
    if (created != null && mounted) scopeTo(created.id);
  }

  List<Widget> scopedHeaderActions(
    LocalizationService l10n,
    LibraryList list,
    LibrarySyncStatus status,
    VoidCallback onSync,
  ) => [
    DesktopPillButton(
      key: const ValueKey('desktop_list_add_series'),
      label: l10n.translate('lists_add_series'),
      icon: Icons.playlist_add_rounded,
      onPressed: () => listFlows.addSeries(context, list),
    ),
    Builder(
      builder: (context) => DesktopIconButton(
        key: const ValueKey('desktop_list_menu'),
        icon: Icons.more_horiz_rounded,
        tooltip: l10n.translate('more_options'),
        onPressed: () => listFlows.showMenu(
          context,
          list,
          anchor: globalRectOf(context),
          onDeleted: () => scopeTo(null),
        ),
      ),
    ),
    selection.selectButton(l10n),
    DesktopPillButton(
      label: l10n.translate(status.isSyncing ? 'syncing' : 'sync_now'),
      icon: Icons.sync_rounded,
      onPressed: status.isSyncing ? null : onSync,
    ),
  ];

  Widget? scopedEmpty(LocalizationService l10n) {
    final list = scopedList;
    if (list == null) return null;
    return DesktopEmptyState(
      icon: Icons.playlist_add_rounded,
      message: l10n.translate('lists_empty_series'),
      action: DesktopPillButton(
        label: l10n.translate('lists_add_series'),
        icon: Icons.playlist_add_rounded,
        primary: true,
        onPressed: () => listFlows.addSeries(context, list),
      ),
    );
  }
}
