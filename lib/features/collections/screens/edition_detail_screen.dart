import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/screens/collection_detail_screen.dart';
import 'package:mangabaka_app/features/collections/services/collection_service.dart';
import 'package:mangabaka_app/features/collections/widgets/edition_detail_body.dart';
import 'package:mangabaka_app/features/publisher/widgets/publisher_panel.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

class EditionDetailScreen extends StatefulWidget {
  final String editionId;

  /// Shown at once; the request only refreshes it.
  final Edition? initial;

  /// The collections in this edition the opener already knows; the API lists none.
  final List<SeriesCollection> partOf;
  final CollectionService? service;

  const EditionDetailScreen({
    super.key,
    required this.editionId,
    this.initial,
    this.partOf = const [],
    this.service,
  });

  static Future<void> open(
    BuildContext context, {
    required String id,
    Edition? initial,
    List<SeriesCollection> partOf = const [],
  }) {
    return Navigator.of(context).push(
      AppTransitions.slideRight(
        EditionDetailScreen(editionId: id, initial: initial, partOf: partOf),
      ),
    );
  }

  @override
  State<EditionDetailScreen> createState() => _EditionDetailScreenState();
}

class _EditionDetailScreenState extends State<EditionDetailScreen> {
  late final CollectionService _service =
      widget.service ?? getIt<CollectionService>();
  late Future<Edition> _edition;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _edition = _service.fetchEdition(widget.editionId);
  }

  void _retry() => setState(_load);

  void _openCollection(SeriesCollection collection) {
    Navigator.of(context).push(
      AppTransitions.slideRight(CollectionDetailScreen(collection: collection)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final desktop = DesktopLayout.isActive(context);
    return FutureBuilder<Edition>(
      future: _edition,
      builder: (context, snapshot) {
        final initial = widget.initial;
        // A retry keeps the old error in the snapshot until it settles.
        final settled = snapshot.connectionState == ConnectionState.done;
        final fetched = settled ? snapshot.data : null;
        final error = settled ? snapshot.error : null;
        final edition = fetched == null
            ? initial
            : (initial == null ? fetched : fetched.mergedOver(initial));
        final title = edition?.name ?? l10n.translate('work_edition');
        final Widget body;
        if (edition != null) {
          body = EditionDetailBody(
            edition: edition,
            partOf: widget.partOf,
            onOpenCollection: _openCollection,
            horizontalPadding: desktop ? DesktopTokens.pagePadding : 16,
          );
        } else if (error != null) {
          body = desktop
              ? DesktopEmptyState(
                  icon: Icons.auto_stories_rounded,
                  message: ErrorMessages.describe(error, l10n),
                  action: publisherErrorIsRetryable(error)
                      ? DesktopPillButton(
                          label: l10n.translate('retry'),
                          icon: Icons.refresh_rounded,
                          onPressed: _retry,
                        )
                      : null,
                )
              : PublisherLoadError(error: error, onRetry: _retry, l10n: l10n);
        } else {
          body = const Center(child: MbSpinner());
        }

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
                subtitle: edition == null
                    ? null
                    : l10n.translate('work_edition'),
              ),
              Expanded(child: body),
            ],
          ),
        );
      },
    );
  }
}
