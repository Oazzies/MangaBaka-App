import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/widgets/collection_card.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/widgets/series_section_header.dart';

class EditionDetailBody extends StatelessWidget {
  final Edition edition;
  final List<SeriesCollection> partOf;
  final ValueChanged<SeriesCollection> onOpenCollection;
  final double horizontalPadding;
  final double maxWidth;
  final Alignment alignment;

  const EditionDetailBody({
    super.key,
    required this.edition,
    required this.partOf,
    required this.onOpenCollection,
    this.horizontalPadding = 16,
    this.maxWidth = 800,
    this.alignment = Alignment.topCenter,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            8,
            horizontalPadding,
            32,
          ),
          children: [
            if (edition.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Text(
                  edition.description,
                  style: AppTypography.sans(
                    color: context.colors.text,
                    fontSize: 15,
                    height: 1.5,
                  ),
                ),
              ),
            if (partOf.isNotEmpty) ...[
              SeriesSectionHeader(title: l10n.translate('tab_collections')),
              for (final c in partOf)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: CollectionCard(
                    collection: c,
                    onTap: () => onOpenCollection(c),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
