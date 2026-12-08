import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/widgets/info_rows_card.dart';
import 'package:mangabaka_app/features/series/widgets/series_info_rows.dart';

class EditionDetailBody extends StatelessWidget {
  final Edition edition;
  final double horizontalPadding;
  final double maxWidth;

  const EditionDetailBody({
    super.key,
    required this.edition,
    this.horizontalPadding = 16,
    this.maxWidth = 800,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Align(
      alignment: Alignment.topCenter,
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
            InfoRowsCard(
              label: l10n.translate('details'),
              rows: [
                if (edition.description.isNotEmpty)
                  SeriesInfoRow(
                    label: l10n.translate('description'),
                    value: edition.description,
                  ),
                if (edition.language.isNotEmpty)
                  SeriesInfoRow(
                    label: l10n.translate('language'),
                    value: edition.language,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
