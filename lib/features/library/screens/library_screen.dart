import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/utils/browse_helpers.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/filter_chips_row.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/library/controllers/library_session.dart';
import 'package:mangabaka_app/features/library/controllers/library_tab_coordinator.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/widgets/library_app_bar.dart';
import 'package:mangabaka_app/features/library/widgets/library_body.dart';
import 'package:mangabaka_app/features/library/widgets/library_status_banners.dart';
import 'package:mangabaka_app/features/library/widgets/library_tab_bar.dart';
import 'package:mangabaka_app/features/library/widgets/selection/library_tab_selection.dart';
import 'package:mangabaka_app/features/lists/screens/library_lists_screen.dart';
import 'package:mangabaka_app/features/series/models/autocomplete_series_result.dart';
import 'package:mangabaka_app/features/series/models/series.dart' as api;
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';
import 'package:mangabaka_app/shared/widgets/app_shortcuts.dart';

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

  /// Lists only: grids use the extra width for more columns instead.
  static const double _maxListWidth = 800;

  late final LibraryService _libraryService;
  late final SeriesListDeps _listDeps = SeriesListDeps.fromLocator();
  late final LibrarySession _session;
  late final LibraryTabCoordinator _tabs;
  late final TabController _tabController;
  late final Map<String, ScrollController> _scrollControllers;
  late final LibraryTabSelection _selection;

  final FocusNode _searchFocusNode = FocusNode();

  String _query = '';
  SearchFilters _filters = SearchFilters();
  bool _isSearching = false;

  FocusNode get searchFocusNode => _searchFocusNode;
  Stream<List<LibraryEntry>>? get entriesStream => _session.entriesStream;
  SearchFilters get filters => _filters;
  String get query => _query;

  void enterSearchMode() {
    setState(() => _isSearching = true);
    _searchFocusNode.requestFocus();
  }

  void updateQuery(String value) {
    setState(() => _query = value);
    _tabs.setQuery(value);
    _tabs.autoSwitch();
  }

  void updateFilters(SearchFilters filters) {
    setState(() => _filters = filters);
    _tabs.setFilters(filters);
    _tabs.autoSwitch();
  }

  void handleResultSelected(AutocompleteSeriesResult result) {
    _logger.info('Library autocomplete result selected: ${result.title}');
    _navigateToSeriesDetail(BrowseHelpers.convertAutocompleteToSeries(result));
  }

  @override
  void initState() {
    super.initState();
    _logger.info('Library screen initialized');

    _libraryService = getIt<LibraryService>();

    _tabController = TabController(
      length: LibraryScreenConstants.tabs.length,
      vsync: this,
    );
    _tabController.addListener(_handleTabSelection);
    _tabs = LibraryTabCoordinator(
      controller: _tabController,
      sync: _libraryService.syncStatus,
    );
    _scrollControllers = {
      for (final tab in LibraryScreenConstants.tabs)
        tab.key: ScrollController(),
    };

    _selection = LibraryTabSelection(
      tabs: _tabs,
      library: _libraryService,
      listsService: getIt(),
    );
    _session = LibrarySession(onEntries: _onEntriesUpdate);
    _session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    _session.dispose();
    _selection.dispose();
    _tabController.removeListener(_handleTabSelection);
    _tabs.dispose();
    _tabController.dispose();
    for (final controller in _scrollControllers.values) {
      controller.dispose();
    }
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _handleTabSelection() {
    if (_tabs.settleTab()) setState(() {});
    if (!_tabController.indexIsChanging) return;
    _logger.info('Library tab switched to: ${_tabController.index}');
  }

  void _onSessionChanged() {
    if (!mounted) return;
    setState(() {});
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

  void _exitSearch() {
    setState(() {
      _isSearching = false;
      _query = '';
      _filters = SearchFilters();
    });
    _tabs.reset();
  }

  void _navigateToSeriesDetail(api.Series series) {
    Navigator.of(context)
        .push(
          AppTransitions.slideUp(
            SeriesDetailScreen(series: series, heroTagPrefix: 'library'),
          ),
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
        final isGrid = SettingsManager().resolvedLibraryListStyle.isGrid;

        return _selection.popScope(
          canPop: !_isSearching,
          onPop: _exitSearch,
          child: Scaffold(
            backgroundColor: context.colors.background,
            appBar: _buildAppBar(context),
            body: ValueListenableBuilder<LibrarySyncStatus>(
              valueListenable: _libraryService.syncStatus,
              builder: (context, status, _) => Actions(
                actions: <Type, Action<Intent>>{
                  SearchIntent: CallbackAction<SearchIntent>(
                    onInvoke: (_) {
                      enterSearchMode();
                      return null;
                    },
                  ),
                  RefreshIntent: CallbackAction<RefreshIntent>(
                    onInvoke: (_) {
                      _session.refresh();
                      return null;
                    },
                  ),
                },
                child: WidgetUtils.responsiveConstraint(
                  _buildContent(status),
                  maxWidth: isGrid ? double.infinity : _maxListWidth,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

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
        if (!_filters.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: FilterChipsRow(
              filters: _filters,
              onFiltersChanged: updateFilters,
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

  PreferredSizeWidget? _buildAppBar(BuildContext context) {
    return LibraryAppBar(
      isSearching: _isSearching,
      isLandscape: MediaQuery.orientationOf(context) == Orientation.landscape,
      searchFocusNode: _searchFocusNode,
      entriesStream: _session.entriesStream,
      filters: _filters,
      onEnterSearch: enterSearchMode,
      onExitSearch: _exitSearch,
      onQueryChanged: updateQuery,
      onFiltersChanged: updateFilters,
      onResultSelected: handleResultSelected,
      onOpenLists: _session.isLoggedIn
          ? () => LibraryListsScreen.open(context)
          : null,
      bottom: _buildTabBar(context),
    );
  }

  PreferredSizeWidget _buildTabBar(BuildContext context) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(48),
      child: StreamBuilder<List<LibraryEntry>>(
        stream: _session.entriesStream,
        builder: (context, snapshot) => LibraryTabBar(
          controller: _tabController,
          counts: _tabs.countsFor(snapshot.data ?? const []),
          isLandscape:
              MediaQuery.orientationOf(context) == Orientation.landscape,
        ),
      ),
    );
  }
}
