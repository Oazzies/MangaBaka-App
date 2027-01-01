import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_statistics.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/browse/utils/browse_navigation.dart';
import 'package:mangabaka_app/features/library/models/library_sync_status.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/controllers/year_in_review_controller.dart';
import 'package:mangabaka_app/features/profile/screens/year_in_review_share.dart';
import 'package:mangabaka_app/features/profile/services/year_in_review_service.dart';
import 'package:mangabaka_app/features/profile/widgets/public/public_profile_body.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/reading_per_month_chart.dart';
import 'package:mangabaka_app/features/profile/widgets/year_in_review/year_in_review_body.dart';
import 'package:mangabaka_app/features/profile/widgets/year_in_review/year_in_review_tile.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

class YearInReviewScreen extends StatefulWidget {
  final int year;

  const YearInReviewScreen({super.key, required this.year});

  static Future<void> open(BuildContext context, int year) => Navigator.of(
    context,
  ).push(AppTransitions.slideRight(YearInReviewScreen(year: year)));

  @override
  State<YearInReviewScreen> createState() => _YearInReviewScreenState();
}

class _YearInReviewScreenState extends State<YearInReviewScreen> {
  late final YearInReviewController _controller = YearInReviewController(
    getIt<YearInReviewService>(),
    widget.year,
  );

  final ValueListenable<LibrarySyncStatus> _sync =
      getIt<LibraryService>().syncStatus;
  late bool _syncing;

  @override
  void initState() {
    super.initState();
    _syncing = _sync.value.isSyncing;
    _sync.addListener(_onSync);
    _controller.load();
  }

  /// Covers, scores and genres come from the library, so a year read while that was still
  /// coming in misses some.
  void _onSync() {
    final syncing = _sync.value.isSyncing;
    if (syncing == _syncing) return;
    setState(() => _syncing = syncing);
    if (!syncing) _controller.load();
  }

  @override
  void dispose() {
    _sync.removeListener(_onSync);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([LocalizationService(), _controller]),
      builder: (context, _) =>
          DesktopLayout.isActive(context) ? _desktop() : _phone(),
    );
  }

  /// Null while there is nothing to share.
  VoidCallback? get _share => switch (_controller.review) {
    final review?
        when !_syncing &&
            !_controller.loading &&
            !review.isEmpty &&
            review.year == _controller.year =>
      () => shareYearInReview(context, review),
    _ => null,
  };

  int get _shownYear => _controller.review?.year ?? _controller.year;

  Widget _phone() {
    final l10n = LocalizationService();
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: mbScreenAppBar(
        title: yearInReviewTitle(_shownYear),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            tooltip: l10n.translate('share'),
            onPressed: _share,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: WidgetUtils.responsiveConstraint(_content(16)),
      ),
    );
  }

  Widget _desktop() {
    final navigator = Navigator.of(context);
    return Scaffold(
      backgroundColor: context.colors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopPageHeader(
            leading: navigator.canPop()
                ? DesktopIconButton(
                    icon: Icons.arrow_back_rounded,
                    onPressed: navigator.maybePop,
                  )
                : null,
            title: yearInReviewTitle(_shownYear),
            actions: [
              DesktopPillButton(
                label: LocalizationService().translate('share'),
                icon: Icons.share_rounded,
                onPressed: _share,
              ),
            ],
          ),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: DesktopTokens.maxPageWidth,
                ),
                child: _content(DesktopTokens.pagePadding),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(double padding) {
    final years = _controller.years;
    final review = _controller.review;
    final error = _controller.error;
    final Widget body;
    if (error != null) {
      body = PublicProfileMessage(
        message: ErrorMessages.describe(error),
        onRetry: _controller.load,
      );
    } else if (review == null) {
      body = const Center(child: MbSpinner());
    } else if (review.isEmpty) {
      body = PublicProfileMessage(
        message: LocalizationService().translate('activity_empty'),
      );
    } else {
      body = SingleChildScrollView(
        key: ValueKey(review.year),
        padding: EdgeInsets.fromLTRB(
          padding,
          years.length > 1 ? 0 : 16,
          padding,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
        child: YearInReviewBody(
          review: review,
          genreLabel: getIt<MetadataService>().getGenreLabel,
          onGenre: (genre) => BrowseNavigation.searchByGenre(context, genre),
          onSeries: (series) => Navigator.of(
            context,
          ).push(AppTransitions.slideUp(SeriesDetailScreen(series: series))),
          switchBuilder: DesktopLayout.isActive(context)
              ? DesktopMetricSwitch.new
              : ReadingMetricPills.new,
        ),
      );
    }
    if (years.length < 2) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(padding, 8, padding, 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final year in years)
                MbPill(
                  label: '$year',
                  selected: year == _controller.year,
                  onTap: () => _controller.select(year),
                ),
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }
}
