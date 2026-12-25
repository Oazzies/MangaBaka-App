import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/date_utils.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/models/work_detail.dart';
import 'package:mangabaka_app/features/collections/widgets/info_rows_card.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/widgets/series_info_rows.dart';

class WorkDetailFacts extends StatelessWidget {
  final WorkDetail work;
  final ValueChanged<SeriesCollection> onOpenPublisher;
  final ValueChanged<Edition> onOpenEdition;

  const WorkDetailFacts({
    super.key,
    required this.work,
    required this.onOpenPublisher,
    required this.onOpenEdition,
  });

  static String _mm(double v) {
    final rounded = double.parse(v.toStringAsFixed(2));
    return rounded == rounded.roundToDouble()
        ? rounded.toInt().toString()
        : rounded.toString();
  }

  static void _copy(BuildContext context, String text) {
    Clipboard.setData(ClipboardData(text: text));
    AppSnackBar.show(
      context,
      LocalizationService()
          .translate('copied_to_clipboard')
          .replaceAll('{text}', text),
    );
  }

  static Widget _identifier(
    BuildContext context,
    LocalizationService l10n,
    WorkIdentifier id,
  ) => Row(
    children: [
      Expanded(
        child: SeriesInfoRow(label: id.name, value: id.value),
      ),
      WidgetUtils.tooltip(
        message: l10n
            .translate('copy_identifier')
            .replaceAll('{name}', id.name.toUpperCase()),
        child: IconButton(
          icon: const Icon(Icons.copy_rounded, size: 20),
          padding: const EdgeInsets.all(8),
          color: context.colors.textMuted,
          onPressed: () => _copy(context, id.value),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final w = work;
    final publishers = <String, SeriesCollection>{
      for (final c in w.collections)
        if (c.publisherName.isNotEmpty) c.publisherName: c,
    };
    final editions = {for (final e in w.editions) e.name: e};
    final trim = w.trimMm;

    Widget row(String key, String value) =>
        SeriesInfoRow(label: l10n.translate(key), value: value);

    return InfoRowsCard(
      label: l10n.translate('details'),
      rows: [
        if (w.releaseDate.isNotEmpty)
          row('work_release_date', AppDateUtils.formatFullDate(w.releaseDate)),
        if (w.pages case final pages? when pages > 0)
          row('work_pages', '$pages'),
        if (w.prices.isNotEmpty) row('work_price', w.prices.join('  ·  ')),
        for (final id in w.identifiers) _identifier(context, l10n, id),
        if (trim != null)
          row(
            'work_trim',
            l10n
                .translate('work_trim_value')
                .replaceAll('{width}', _mm(trim.$1))
                .replaceAll('{height}', _mm(trim.$2)),
          ),
        if (w.chapters.isNotEmpty)
          row(
            'chapters',
            w.chapters.split(',').map((c) => c.trim()).join(', '),
          ),
        if (w.partOfVolume.isNotEmpty)
          row('work_part_of_volume', w.partOfVolume),
        if (w.revision.isNotEmpty) row('work_revision', w.revision),
        if (w.note.isNotEmpty) row('work_note', w.note),
        if (publishers.isNotEmpty)
          SeriesInfoLinkedRow(
            label: l10n.translate('work_publisher'),
            items: publishers.keys.toList(),
            isLinked: (name) => publishers[name]!.publisherId.isNotEmpty,
            onTap: (name) => onOpenPublisher(publishers[name]!),
          ),
        if (editions.isNotEmpty)
          SeriesInfoLinkedRow(
            label: l10n.translate('work_edition'),
            items: editions.keys.toList(),
            onTap: (name) => onOpenEdition(editions[name]!),
          ),
      ],
    );
  }
}
