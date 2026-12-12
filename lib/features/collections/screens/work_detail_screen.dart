import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/models/work_detail.dart';
import 'package:mangabaka_app/features/collections/screens/collection_detail_screen.dart';
import 'package:mangabaka_app/features/collections/screens/edition_detail_screen.dart';
import 'package:mangabaka_app/features/collections/services/collection_service.dart';
import 'package:mangabaka_app/features/collections/widgets/work_detail_body.dart';
import 'package:mangabaka_app/features/publisher/screens/publisher_detail_screen.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/series/widgets/series_detail_error_banner.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

class WorkDetailScreen extends StatefulWidget {
  final String workId;

  /// The list row this was opened from, for the title while the work loads.
  final SeriesWork? initial;

  /// The series or collection page underneath; opening it again just steps back.
  final String? originSeriesId;
  final String? originCollectionId;
  final CollectionService? service;

  const WorkDetailScreen({
    super.key,
    required this.workId,
    this.initial,
    this.originSeriesId,
    this.originCollectionId,
    this.service,
  });

  static Future<void> open(
    BuildContext context, {
    required String id,
    SeriesWork? initial,
    String? originSeriesId,
    String? originCollectionId,
  }) {
    return Navigator.of(context).push(
      AppTransitions.slideRight(
        WorkDetailScreen(
          workId: id,
          initial: initial,
          originSeriesId: originSeriesId,
          originCollectionId: originCollectionId,
        ),
      ),
    );
  }

  @override
  State<WorkDetailScreen> createState() => _WorkDetailScreenState();
}

class _WorkDetailScreenState extends State<WorkDetailScreen> {
  static final _logger = LoggingService.logger;

  late final CollectionService _service =
      widget.service ?? getIt<CollectionService>();
  final LocalizationService _l10n = LocalizationService();
  late Future<WorkDetail> _work;
  bool _openingSeries = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _work = _service.fetchWork(widget.workId);
  }

  void _retry() => setState(_load);

  Future<void> _openSeries(WorkDetail work) async {
    if (work.seriesId == widget.originSeriesId) {
      Navigator.of(context).maybePop();
      return;
    }
    if (_openingSeries) return;
    setState(() => _openingSeries = true);
    try {
      final series = await getIt<SeriesService>().fetchSeries(work.seriesId);
      if (!mounted) return;
      await Navigator.of(
        context,
      ).push(AppTransitions.slideRight(SeriesDetailScreen(series: series)));
    } catch (e, st) {
      _logger.warning('Opening series ${work.seriesId} failed', e, st);
      if (mounted) {
        AppSnackBar.show(
          context,
          _l10n.translate('open_series_failed'),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _openingSeries = false);
    }
  }

  void _openCollection(SeriesCollection collection) {
    if (collection.id == widget.originCollectionId) {
      Navigator.of(context).maybePop();
      return;
    }
    Navigator.of(context).push(
      AppTransitions.slideRight(CollectionDetailScreen(collection: collection)),
    );
  }

  void _openPublisher(SeriesCollection c) => PublisherDetailScreen.open(
    context,
    id: c.publisherId,
    name: c.publisherName,
  );

  void _openEdition(WorkDetail work, Edition e) => EditionDetailScreen.open(
    context,
    id: e.id,
    initial: e,
    partOf: [
      for (final c in work.collections)
        if (c.editionName == e.name) c,
    ],
  );

  @override
  Widget build(BuildContext context) {
    final desktop = DesktopLayout.isActive(context);
    return FutureBuilder<WorkDetail>(
      future: _work,
      builder: (context, snapshot) {
        // A retry keeps the old error in the snapshot until it settles.
        final settled = snapshot.connectionState == ConnectionState.done;
        final work = settled ? snapshot.data : null;
        final error = settled ? snapshot.error : null;
        final title =
            work?.collectionTitle ??
            widget.initial?.seriesTitle ??
            _l10n.translate('tab_works');
        final body = work != null
            ? WorkDetailBody(
                work: work,
                openingSeries: _openingSeries,
                onOpenSeries: () => _openSeries(work),
                onOpenCollection: _openCollection,
                onOpenPublisher: _openPublisher,
                onOpenEdition: (e) => _openEdition(work, e),
                horizontalPadding: desktop ? DesktopTokens.pagePadding : 16,
                coverWidth: desktop ? 200 : 120,
              )
            : error != null
            ? _error(error, desktop)
            : const Center(child: MbSpinner());

        if (!desktop) {
          return Scaffold(
            backgroundColor: context.colors.background,
            appBar: mbScreenAppBar(title: title),
            body: SafeArea(top: false, child: body),
          );
        }
        return Scaffold(
          backgroundColor: context.colors.background,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DesktopPageHeader(
                leading: DesktopIconButton(
                  icon: Icons.arrow_back_rounded,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                title: title,
              ),
              Expanded(child: body),
            ],
          ),
        );
      },
    );
  }

  Widget _error(Object error, bool desktop) {
    final message = SeriesDetailErrorBanner.messageFor(error, _l10n);
    final retryable = SeriesDetailErrorBanner.isRetryable(error);
    if (desktop) {
      return DesktopEmptyState(
        icon: Icons.menu_book_rounded,
        message: message,
        action: retryable
            ? DesktopPillButton(
                label: _l10n.translate('retry'),
                icon: Icons.refresh_rounded,
                onPressed: _retry,
              )
            : null,
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.sans(
                color: context.colors.textMuted,
                fontSize: 14,
              ),
            ),
            if (retryable) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: _retry,
                child: Text(_l10n.translate('retry')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
