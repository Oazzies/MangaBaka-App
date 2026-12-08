import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/widgets/beside_or_below.dart';
import 'package:mangabaka_app/features/library/import/import_export_screen.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/utils/number_utils.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/library/desktop_library_lists_section.dart';
import 'package:mangabaka_app/desktop/screens/library/desktop_library_selection.dart';
import 'package:mangabaka_app/desktop/screens/library/desktop_library_status_list.dart';
import 'package:mangabaka_app/desktop/screens/lists/desktop_lists_page.dart';
import 'package:mangabaka_app/desktop/shell/desktop_shell.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_filter_panel.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_list_controls.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_sign_in_prompt.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/utils/browse_helpers.dart';
import 'package:mangabaka_app/features/library/constants/library_screen_constants.dart';
import 'package:mangabaka_app/features/library/controllers/library_order_freeze.dart';
import 'package:mangabaka_app/features/library/controllers/library_selection_controller.dart';
import 'package:mangabaka_app/features/library/controllers/library_session.dart';
import 'package:mangabaka_app/features/library/controllers/library_filter_cache.dart';
import 'package:mangabaka_app/features/library/helpers/library_filter_helper.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/widgets/library_grid_list.dart';
import 'package:mangabaka_app/features/library/widgets/library_search_bar.dart';
import 'package:mangabaka_app/features/library/widgets/library_status_banners.dart';
import 'package:mangabaka_app/features/lists/controllers/library_lists_controller.dart';
import 'package:mangabaka_app/features/lists/models/library_list.dart';
import 'package:mangabaka_app/features/lists/services/library_lists_service.dart';
import 'package:mangabaka_app/features/lists/widgets/library_list_flows.dart';
import 'package:mangabaka_app/features/lists/widgets/list_action_menu.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/autocomplete_series_result.dart';
import 'package:mangabaka_app/features/series/models/series.dart' as api;
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/series/widgets/series_list_skeleton.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

part 'desktop_library_rail_part.dart';
part 'desktop_library_lists_part.dart';
part 'desktop_library_main_part.dart';

class DesktopLibraryScreen extends StatefulWidget {
  static final GlobalKey<DesktopLibraryScreenState> stateKey =
      GlobalKey<DesktopLibraryScreenState>();

  const DesktopLibraryScreen({super.key});

  @override
  State<DesktopLibraryScreen> createState() => DesktopLibraryScreenState();
}

class DesktopLibraryScreenState extends State<DesktopLibraryScreen>
    with _DesktopLibraryListsScope
    implements DesktopRefreshable {
  static final _logger = LoggingService.logger;

  static const String allKey = 'all';

  late final LibraryService _libraryService;
  late final SeriesListDeps _listDeps = SeriesListDeps.fromLocator();
  late final LibrarySession _session;
  late final LibraryOrderFreeze _order;
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();

  List<LibraryEntry>? _entries;
  String _status = LibraryScreenConstants.tabs.first.key;
  String _query = '';
  SearchFilters _filters = SearchFilters();

  void focusSearch() => _searchFocus.requestFocus();

  @override
  Future<void> refresh() async {
    await Future.wait([_session.refresh(), lists.refresh()]);
  }

  /// For the `/my/lists` deep link.
  void openLists() => openListsPage();

  @override
  void didScopeToList() => _status = allKey;

  @override
  void initState() {
    super.initState();
    _libraryService = getIt<LibraryService>();
    _session = LibrarySession(onEntries: _onEntries);
    _order = LibraryOrderFreeze(sync: _libraryService.syncStatus);
    _session.addListener(_onSession);
    initLists();
  }

  @override
  void dispose() {
    _session.removeListener(_onSession);
    _session.dispose();
    _order.dispose();
    disposeLists();
    _scrollController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSession() {
    if (!mounted) return;
    setState(() {
      if (!_session.isLoggedIn) _entries = null;
    });
  }

  void _onEntries(List<LibraryEntry> entries) {
    if (!mounted) return;
    lists.setEntries(entries);
    selection.controller.retain({for (final e in entries) e.series.id});
    setState(() => _entries = entries);
    selection.controller.scopeChanged();
  }

  @override
  DesktopLibraryShown? selectionShown() {
    final entries = _entries;
    if (entries == null) return null;
    return (
      entries: _helper(entries).getByTabOrAll(_status),
      state: _status == allKey ? null : _status,
      listId: listScope,
      query: _query,
      filters: _filters,
    );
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

  void _openDetail(api.Series series) {
    final selection = this.selection.controller;
    if (selection.isSelecting) return selection.toggle(series.id);
    Navigator.of(context)
        .push(AppTransitions.slideUp(SeriesDetailScreen(series: series)))
        .then((_) {
          if (mounted) _order.thaw();
        });
  }

  void _onResultSelected(AutocompleteSeriesResult result) {
    _logger.info('Library autocomplete result selected: ${result.title}');
    _openDetail(BrowseHelpers.convertAutocompleteToSeries(result));
  }

  final LibraryFilterCache _filterCache = LibraryFilterCache();

  LibraryFilterHelper _helper(List<LibraryEntry> entries) =>
      _filterCache.helperFor(
        entries: scopedEntries(entries),
        query: _query,
        filters: _filters,
        contentPreferences: SettingsManager().contentPreferences,
        defaultSortBy: SettingsManager().librarySort,
        frozenOrder: _order,
        orderScope: (listScope, _status),
      );

  void _setQuery(String q) {
    setState(() => _query = q);
    _followMatches();
    selection.controller.scopeChanged();
  }

  void _setFilters(SearchFilters f) {
    setState(() => _filters = f);
    _followMatches();
    selection.controller.scopeChanged();
  }

  void _setStatus(String key) {
    setState(() => _status = key);
    selection.controller.scopeChanged();
  }

  /// The status the user was on is rarely what a search meant, so an empty one switches to All.
  void _followMatches() {
    final entries = _entries;
    if (entries == null || _status == allKey) return;
    if (_query.isEmpty && _filters.isEmpty) return;
    final helper = _helper(entries);
    if (helper.getByTab(_status).isNotEmpty) return;
    if (helper.getFilteredAndSorted().isEmpty) return;
    setState(() => _status = allKey);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        LocalizationService(),
        SettingsManager(),
        _order,
      ]),
      builder: (context, _) {
        final l10n = LocalizationService();

        if (!_session.isLoggedIn) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DesktopPageHeader(title: l10n.translate('library')),
              Expanded(
                child: DesktopSignInPrompt(
                  message: l10n.translate('login_prompt_library'),
                  onLogin: _login,
                ),
              ),
            ],
          );
        }

        final entries = _entries;
        final helper = entries == null ? null : _helper(entries);
        final counts = helper?.countsByTab() ?? const <String, int>{};
        final total = helper?.getFilteredAndSorted().length ?? 0;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DesktopSidePanel(
              child: DesktopFilterPanel(
                filters: _filters,
                onChanged: _setFilters,
                searchService: getIt<SeriesSearchService>(),
                metadata: getIt<MetadataService>(),
                tagsByName: true,
                header: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DesktopLibraryStatusList(
                      allKey: allKey,
                      selected: _status,
                      counts: counts,
                      total: total,
                      onSelected: _setStatus,
                    ),
                    const SizedBox(height: 28),
                    DesktopLibraryListsSection(
                      lists: lists,
                      flows: listFlows,
                      selectedId: listScope,
                      onSelect: (id) => scopeTo(id == listScope ? null : id),
                      onCreate: createList,
                      onManage: openListsPage,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(child: _main(l10n, helper, total)),
          ],
        );
      },
    );
  }
}
