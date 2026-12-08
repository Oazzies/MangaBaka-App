import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/models/work_detail.dart';
import 'package:mangabaka_app/features/collections/widgets/collection_card.dart';
import 'package:mangabaka_app/features/collections/widgets/work_detail_facts.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/widgets/description_section.dart';
import 'package:mangabaka_app/features/series/widgets/series_link_list.dart';
import 'package:mangabaka_app/features/series/widgets/series_section_header.dart';

class WorkDetailBody extends StatelessWidget {
  final WorkDetail work;
  final bool openingSeries;
  final VoidCallback onOpenSeries;
  final ValueChanged<SeriesCollection> onOpenCollection;
  final ValueChanged<SeriesCollection> onOpenPublisher;
  final ValueChanged<Edition> onOpenEdition;
  final double horizontalPadding;
  final double coverWidth;

  const WorkDetailBody({
    super.key,
    required this.work,
    required this.openingSeries,
    required this.onOpenSeries,
    required this.onOpenCollection,
    required this.onOpenPublisher,
    required this.onOpenEdition,
    this.horizontalPadding = 16,
    this.coverWidth = 120,
  });

  /// Below this the facts follow the description; from here they sit in a side column.
  static const double _sideColumnMinWidth = 960;
  static const double _sideColumnWidth = 360;
  static const double _singleColumnMaxWidth = 800;
  static const double _maxWidth = 1400;
  static const double _gap = 24;

  /// The work's own label: its number, or its subtitle when it has none.
  static String label(WorkDetail w, LocalizationService l10n) {
    if (w.sequence.isNotEmpty) {
      return l10n.translate('volume_title').replaceAll('{index}', w.sequence);
    }
    return w.subTitle.isNotEmpty ? w.subTitle : w.collectionTitle;
  }

  @override
  Widget build(BuildContext context) {
    return DerivedLayoutBuilder<bool>(
      derive: (c) => c.maxWidth >= _sideColumnMinWidth,
      builder: (context, side) {
        final main = [
          _header(context),
          if (work.description.isNotEmpty) _description(),
          if (!side) ..._facts(),
          if (work.collections.isNotEmpty) _collections(context),
        ];
        final padding = EdgeInsets.fromLTRB(
          horizontalPadding,
          8,
          horizontalPadding,
          40,
        );
        if (!side) {
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: _singleColumnMaxWidth,
              ),
              child: ListView(padding: padding, children: _spaced(main)),
            ),
          );
        }
        return SingleChildScrollView(
          padding: padding,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _spaced(main),
                    ),
                  ),
                  const SizedBox(width: _gap + 8),
                  SizedBox(
                    width: _sideColumnWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _spaced(_facts()),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _description() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SeriesSectionHeader(
        title: LocalizationService().translate('description'),
      ),
      DescriptionSection(description: work.description),
    ],
  );

  List<Widget> _facts() => [
    WorkDetailFacts(
      work: work,
      onOpenPublisher: onOpenPublisher,
      onOpenEdition: onOpenEdition,
    ),
    if (work.links.isNotEmpty) SeriesLinkList(links: work.links),
  ];

  static List<Widget> _spaced(List<Widget> items) => [
    for (var i = 0; i < items.length; i++) ...[
      if (i > 0) const SizedBox(height: _gap),
      items[i],
    ],
  ];

  Widget _header(BuildContext context) {
    final l10n = LocalizationService();
    final colors = context.colors;
    final cover = work.coverUrl;
    final title = label(work, l10n);
    final showSubTitle = work.subTitle.isNotEmpty && work.subTitle != title;
    final rating = work.coverRating ?? work.seriesContentRating;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (cover != null) ...[
          MbCover(
            url: cover,
            width: coverWidth,
            memCacheWidth: WidgetUtils.decodeWidth(context, coverWidth),
            blurred: WidgetUtils.isRatingBlurred(rating),
          ),
          const SizedBox(width: 16),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.display(color: colors.text, fontSize: 24),
              ),
              if (showSubTitle) ...[
                const SizedBox(height: 4),
                Text(
                  work.subTitle,
                  style: AppTypography.sans(
                    color: colors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ],
              if (work.seriesId.isNotEmpty) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: openingSeries ? null : onOpenSeries,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 36),
                  ),
                  child: Text(l10n.translate('open_series').toUpperCase()),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _collections(BuildContext context) {
    final l10n = LocalizationService();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SeriesSectionHeader(title: l10n.translate('tab_collections')),
        for (final c in work.collections)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: CollectionCard(
              collection: c,
              onTap: () => onOpenCollection(c),
            ),
          ),
      ],
    );
  }
}
