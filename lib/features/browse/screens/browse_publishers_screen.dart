import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_controller.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_search.dart';
import 'package:mangabaka_app/features/browse/models/browse_type.dart';
import 'package:mangabaka_app/features/browse/widgets/filters/publisher_sort_sheet.dart';
import 'package:mangabaka_app/features/browse/widgets/results/back_to_top_button.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_content.dart';
import 'package:mangabaka_app/features/browse/widgets/results/browse_results_status_widgets.dart';
import 'package:mangabaka_app/features/browse/widgets/search/search_scaffold.dart';
import 'package:mangabaka_app/features/browse/widgets/search/section_search_app_bar.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_lookup_service.dart';

class BrowsePublishersScreen extends StatefulWidget {
  const BrowsePublishersScreen({super.key});

  @override
  State<BrowsePublishersScreen> createState() => _BrowsePublishersScreenState();
}

class _BrowsePublishersScreenState extends State<BrowsePublishersScreen> {
  late final SeriesListDeps _listDeps = SeriesListDeps.fromLocator();
  final BrowseController _controller = BrowseController(
    only: BrowseType.publishers,
    sourceLookup: getIt<SourceLookupService>(),
  );
  late final BrowseSearch _search = BrowseSearch(
    text: _controller.searchController,
    isSearching: () => _controller.currentSearchQuery.isNotEmpty,
    onExit: _onSearchLeft,
  );
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _controller.searchSeries();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _search.onDesktop = DesktopLayout.isActive(context);
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onTyped(String text) {
    if (text == _controller.currentSearchQuery) return;
    _typing?.cancel();
    // Emptied, the controller asks for the whole list by itself.
    _controller.updateSearchQuery(text);
    if (text.isEmpty) return;
    _typing = Timer(AppConstants.debounceDelay, _controller.searchSeries);
  }

  void _submit(String text) {
    _onTyped(text);
    if (text.isEmpty) return;
    _typing?.cancel();
    _controller.searchSeries();
  }

  /// The order is set from the field, so it goes behind the icon with it.
  void _onSearchLeft() {
    _onTyped('');
    if (_search.hides) _controller.setPublisherSort(null);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([LocalizationService(), _controller, _search]),
    builder: (context, _) => SectionSearchScope(
      searching: _search.isActive,
      onSearch: _search.open,
      onExit: _search.exit,
      child: SearchScaffold(
        search: _search,
        field: _field,
        title: LocalizationService().translate('publishers'),
        clearance: DesktopLayout.isActive(context)
            ? DesktopTokens.windowControlsClearance
            : 4,
        body: NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            _controller.checkScroll();
            return false;
          },
          child: WidgetUtils.responsiveConstraint(
            SafeArea(
              top: false,
              bottom: _search.position != SearchBarPosition.bottom,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(children: [_results()]),
              ),
            ),
          ),
        ),
        backToTop: _controller.showBackToTop
            ? BackToTopButton(onPressed: _controller.scrollToTop)
            : null,
      ),
    ),
  );

  Widget _field(BuildContext context, VoidCallback? onBack) =>
      SectionSearchField(
        focusNode: _search.focus,
        controller: _search.text,
        hint: LocalizationService().translate('search_publishers_hint'),
        onChanged: _onTyped,
        onSubmitted: _submit,
        onExit: onBack,
        filtersActive: _controller.publisherSort != null,
        onFilterTap: () => showPublisherSortSheet(
          context,
          current: _controller.publisherSort,
          onSelected: _controller.setPublisherSort,
        ),
      );

  Widget _results() => BrowseContent(
    searchResults: _controller.searchResults,
    browseType: BrowseType.publishers,
    isLoading: _controller.isLoading,
    isLoadingMore: _controller.isLoadingMore,
    scrollController: _controller.scrollController,
    error: _controller.error,
    onRetry: _controller.searchSeries,
    loadMoreFailed: _controller.loadMoreFailed,
    onRetryLoadMore: _controller.retryLoadMore,
    onNavigateToDetail: (_) {},
    onNavigateToResults: (_, _, {type, staff, publisher}) {},
    onPublisherTap: _search.focus.unfocus,
    deps: _listDeps,
    landing: const BrowseResultsEmpty(),
    horizontalInset: 0,
  );
}
