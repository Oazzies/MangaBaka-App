import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/browse/utils/browse_helpers.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_chips_row.dart';
import 'package:mangabaka_app/features/library/controllers/library_search.dart';
import 'package:mangabaka_app/features/library/controllers/library_session.dart';
import 'package:mangabaka_app/features/library/controllers/library_tab_coordinator.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/models/library_tab_order.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/widgets/library_app_bar.dart';
import 'package:mangabaka_app/features/library/widgets/library_body.dart';
import 'package:mangabaka_app/features/library/widgets/library_content_width.dart';
import 'package:mangabaka_app/features/library/widgets/library_search_bar.dart';
import 'package:mangabaka_app/features/library/widgets/library_search_row.dart';
import 'package:mangabaka_app/features/library/widgets/library_shortcuts.dart';
import 'package:mangabaka_app/features/library/widgets/library_status_banners.dart';
import 'package:mangabaka_app/features/library/widgets/library_tab_bar.dart';
import 'package:mangabaka_app/features/library/widgets/selection/library_tab_selection.dart';
import 'package:mangabaka_app/features/lists/screens/library_lists_screen.dart';
import 'package:mangabaka_app/features/series/models/autocomplete_series_result.dart';
import 'package:mangabaka_app/features/series/models/series.dart' as api;
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_screen.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

class LibraryScreen extends StatefulWidget {
  static final GlobalKey<LibraryScreenState> libraryScreenKey =
      GlobalKey<LibraryScreenState>();

  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => LibraryScreenState();
}

class LibraryScreenState extends State<LibraryScreen>
    with TickerProviderStateMixin {
  static final _logger = LoggingService.logger;

  late final LibraryService _libraryService;
  late final SeriesListDeps _listDeps = SeriesListDeps.fromLocator();
  late final LibrarySession _session;
  late final LibraryTabCoordinator _tabs;
  late final TabController _tabController;
  late final Map<String, ScrollController> _scrollControllers;
  late final LibraryTabSelection _selection;
  late final LibrarySearch _search;

  /// Keeps what is typed when a rotation or a setting moves the field to another row.
  final GlobalKey _searchKey = GlobalKey();

  void handleResultSelected(AutocompleteSeriesResult result) {
    _logger.info('Library autocomplete result selected: ${result.title}');
    _navigateToSeriesDetail(BrowseHelpers.convertAutocompleteToSeries(result));
  }

  @override
  void initState() {
    super.initState();
    _logger.info('Library screen initialized');

    _libraryService = getIt<LibraryService>();

    final order = LibraryTabOrder.stored;
    _tabController = TabController(length: order.length, vsync: this);
    _tabController.addListener(_handleTabSelection);
    _tabs = LibraryTabCoordinator(
      controller: _tabController,
      tabs: order,
      sync: _libraryService.syncStatus,
    );
    _scrollControllers = {
      for (final tab in order) tab.key: ScrollController(),
    };
    _search = LibrarySearch(_tabs)..addListener(_rebuild);
    SettingsManager().addListener(_arrangeTabs);

    _selection = LibraryTabSelection(
      tabs: _tabs,
      library: _libraryService,
      listsService: getIt(),
    );
    _session = LibrarySession(onEntries: _onEntriesUpdate);
    _session.addListener(_rebuild);
  }

  @override
  void dispose() {
    SettingsManager().removeListener(_arrangeTabs);
    _session.removeListener(_rebuild);
    _session.dispose();
    _selection.dispose();
    _search
      ..removeListener(_rebuild)
      ..dispose();
    _tabController.removeListener(_handleTabSelection);
    _tabs.dispose();
    _tabController.dispose();
    for (final controller in _scrollControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _arrangeTabs() => _tabs.arrange(LibraryTabOrder.stored);

  void _handleTabSelection() {
    if (_tabs.settleTab()) setState(() {});
    if (!_tabController.indexIsChanging) return;
    _logger.info('Library tab switched to: ${_tabController.index}');
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _onEntriesUpdate(List<LibraryEntry> entries) {
    if (!mounted) return;
    _tabs.setEntries(entries);
    _tabs.autoSwitch();
  }

  Future<void> _login() async {
    final errorKey = await _session.login();
    if (errorKey == null || !mounted) return;
    AppSnackBar.show(
      context,
      LocalizationService().translate(errorKey),
      isError: true,
    );
  }

  void _navigateToSeriesDetail(api.Series series) {
    // Otherwise the keyboard comes back up on return.
    _search.focus.unfocus();
    Navigator.of(context)
        .push(
          AppTransitions.slideUp(SeriesDetailScreen(series: series)),
        )
        .then((_) {
          if (mounted) setState(_tabs.thawAll);
        });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([LocalizationService(), SettingsManager()]),
      builder: (context, _) {
        return _selection.popScope(
          canPop: !_search.isActive,
          onPop: _search.exit,
          child: DerivedLayoutBuilder<bool>(
            derive: _isTooLowForTitle,
            builder: (context, tabsOnly) => Scaffold(
              backgroundColor: context.colors.background,
              appBar: _buildAppBar(context, tabsOnly: tabsOnly),
              body: Column(
                children: [
                  Expanded(
                    child: ValueListenableBuilder<LibrarySyncStatus>(
                      valueListenable: _libraryService.syncStatus,
                      builder: (context, status, _) => LibraryShortcuts(
                        onSearch: _search.open,
                        onRefresh: _session.refresh,
                        child: WidgetUtils.responsiveConstraint(
                          _buildContent(status),
                          maxWidth: _maxWidth,
                        ),
                      ),
                    ),
                  ),
                  if (_search.position == LibrarySearchPosition.bottom)
                    LibraryBottomSearch(search: _buildSearch()),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// The grid centres its own columns, but what stands above it may use the whole width.
  double get _maxWidth =>
      SettingsManager().resolvedLibraryListStyle.isGrid
      ? double.infinity
      : LibraryContentWidth.max(SettingsManager());

  Widget _buildContent(LibrarySyncStatus status) {
    return Column(
      children: [
        LibraryStatusBanners(
          status: status,
          isIncomplete: _session.isIncomplete,
          onRetrySync: _session.refresh,
          onDismissError: () => _libraryService.syncStatus.value =
              _libraryService.syncStatus.value.copyWith(clearError: true),
          onImportFullLibrary: _session.importFullLibrary,
        ),
        if (!_search.filters.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: FilterChipsRow(
              filters: _search.filters,
              onFiltersChanged: _search.setFilters,
              metadata: getIt<MetadataService>(),
            ),
          ),
        Expanded(
          child: _selection.overlay(
            LibraryBody(
              loggedIn: _session.isLoggedIn,
              entriesStream: _session.entriesStream,
              filterFor: _tabs.filterFor,
              frozenOrders: _tabs.frozenOrders,
              tabController: _tabController,
              tabs: _tabs.tabs,
              scrollControllers: _scrollControllers,
              onRefresh: _session.refresh,
              onLogin: _login,
              onItemTap: _selection.tapOr(_navigateToSeriesDetail),
              deps: _listDeps,
              selection: _selection.controller,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearch() => LibrarySearchBar(
    key: _searchKey,
    controller: _search.text,
    focusNode: _search.focus,
    entriesStream: _session.entriesStream,
    onResultSelected: handleResultSelected,
    onChanged: _search.setQuery,
    initialFilters: _search.filters,
    onFilterApplied: _search.setFilters,
    onBackTap: _search.isActive ? _search.exit : null,
    suggestionsAbove: _search.position == LibrarySearchPosition.bottom,
  );

  /// With its field at the bottom the keyboard can leave less than both rows and an entry need.
  bool _isTooLowForTitle(BoxConstraints constraints) =>
      _search.position == LibrarySearchPosition.bottom &&
      constraints.maxHeight - MediaQuery.paddingOf(context).top <
          LibraryBottomSearch.minHeightWithTitle;

  PreferredSizeWidget _buildAppBar(
    BuildContext context, {
    required bool tabsOnly,
  }) {
    final position = _search.position;
    return LibraryAppBar(
      isLandscape: MediaQuery.orientationOf(context) == Orientation.landscape,
      searchPosition: position,
      search: position != LibrarySearchPosition.bottom && _search.isShown
          ? _buildSearch()
          : null,
      onOpenSearch: _search.open,
      tabsOnly: tabsOnly,
      onOpenLists: _session.isLoggedIn
          ? () => LibraryListsScreen.open(context)
          : null,
      onOpenTransfer: () => TransferScreen.open(context),
      tabs: _buildTabBar(context),
    );
  }

  PreferredSizeWidget _buildTabBar(BuildContext context) {
    // Read out here: inside the app bar it is already taken off.
    final safeArea = MediaQuery.paddingOf(context);
    return PreferredSize(
      preferredSize: const Size.fromHeight(LibraryTabBar.height),
      child: StreamBuilder<List<LibraryEntry>>(
        stream: _session.entriesStream,
        builder: (context, snapshot) => LibraryTabBar(
          controller: _tabController,
          tabs: _tabs.tabs,
          counts: _tabs.countsFor(snapshot.data ?? const []),
          safeArea: safeArea,
        ),
      ),
    );
  }
}
