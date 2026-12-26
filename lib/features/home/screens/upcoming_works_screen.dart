import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/browse/widgets/search/section_search_app_bar.dart';
import 'package:mangabaka_app/features/collections/screens/work_detail_screen.dart';
import 'package:mangabaka_app/features/home/controllers/upcoming_controller.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/home/services/upcoming_service.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_calendar.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_filter_sheet.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

bool _openingSeries = false;

Future<void> openUpcomingSeries(BuildContext context, SeriesWork work) async {
  if (work.seriesId == null || _openingSeries) return;
  _openingSeries = true;
  try {
    final series = await getIt<SeriesService>().fetchSeries('${work.seriesId}');
    if (!context.mounted) return;
    Navigator.of(
      context,
    ).push(AppTransitions.slideUp(SeriesDetailScreen(series: series)));
  } catch (e, st) {
    LoggingService.logger.warning(
      'Opening series ${work.seriesId} failed',
      e,
      st,
    );
    if (context.mounted) {
      AppSnackBar.show(
        context,
        LocalizationService().translate('open_series_failed'),
        isError: true,
      );
    }
  } finally {
    _openingSeries = false;
  }
}

/// The release calendar: every volume with a date, by day.
class UpcomingWorksScreen extends StatefulWidget {
  final UpcomingData? initial;

  /// The day the list opens on; null starts at the first.
  final DateTime? day;

  /// Opens on the user's own series.
  final bool onlyLibrary;

  /// Gets what the calendar loaded, for the next visit to start from.
  final void Function(UpcomingData data)? onLoaded;

  @visibleForTesting
  final UpcomingService? service;

  const UpcomingWorksScreen({
    super.key,
    this.initial,
    this.day,
    this.onlyLibrary = false,
    this.onLoaded,
    this.service,
  });

  static void open(
    BuildContext context, {
    UpcomingData? initial,
    DateTime? day,
    bool onlyLibrary = false,
    void Function(UpcomingData data)? onLoaded,
  }) {
    Navigator.of(context).push(
      AppTransitions.slideRight(
        UpcomingWorksScreen(
          initial: initial,
          day: day,
          onlyLibrary: onlyLibrary,
          onLoaded: onLoaded,
        ),
      ),
    );
  }

  @override
  State<UpcomingWorksScreen> createState() => _UpcomingWorksScreenState();
}

class _UpcomingWorksScreenState extends State<UpcomingWorksScreen> {
  static const double _maxWidth = 1200;

  final HomeService _home = HomeService();
  final FocusNode _searchFocus = FocusNode();
  late final UpcomingController _controller;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _controller = UpcomingController(
      service:
          widget.service ??
          UpcomingService(
            home: _home,
            auth: getIt<ProfileAuthService>(),
            library: getIt<LibraryService>(),
          ),
      initial: widget.initial,
      onLoaded: widget.onLoaded,
    );
    _controller
      ..setOnlyLibrary(widget.onlyLibrary)
      ..start();
  }

  @override
  void dispose() {
    _controller.dispose();
    _searchFocus.dispose();
    _home.dispose();
    super.dispose();
  }

  void _enterSearch() {
    setState(() => _searching = true);
    _searchFocus.requestFocus();
  }

  void _exitSearch() {
    setState(() => _searching = false);
    _controller.clearSearch();
  }

  void _openFilters() => UpcomingFilterSheet.show(
    context,
    initial: _controller.filter,
    options: _controller.options,
    onApply: _controller.setFilter,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LocalizationService(),
    builder: (context, _) {
      final l10n = LocalizationService();
      return SectionSearchScope(
        searching: _searching,
        onSearch: _enterSearch,
        onExit: _exitSearch,
        child: Scaffold(
          backgroundColor: context.colors.background,
          appBar: SectionSearchAppBar(
            title: l10n.translate('upcoming_releases'),
            searching: _searching,
            onSearch: _enterSearch,
            clearance: DesktopLayout.isActive(context)
                ? DesktopTokens.windowControlsClearance
                : 4,
            field: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => SectionSearchField(
                focusNode: _searchFocus,
                hint: l10n.translate('upcoming_search'),
                onChanged: _controller.setQuery,
                onExit: _exitSearch,
                onFilterTap: _openFilters,
                filtersActive: !_controller.filter.isEmpty,
              ),
            ),
          ),
          body: SafeArea(
            bottom: false,
            child: WidgetUtils.responsiveConstraint(
              UpcomingCalendar(
                controller: _controller,
                initialDay: widget.day,
                libraryToggle: _libraryToggle(l10n),
                onOpenRelease: (r) => openUpcomingSeries(context, r.work),
                onOpenWork: (w) =>
                    WorkDetailScreen.open(context, id: w.id, initial: w),
              ),
              maxWidth: _maxWidth,
            ),
          ),
        ),
      );
    },
  );

  Widget _libraryToggle(LocalizationService l10n) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => Row(
      children: [
        for (final (i, only) in const [false, true].indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: MbPill(
              label: l10n.translate(only ? 'upcoming_from_library' : 'all'),
              selected: _controller.onlyLibrary == only,
              expand: true,
              onTap: () => _controller.setOnlyLibrary(only),
            ),
          ),
        ],
      ],
    ),
  );
}
