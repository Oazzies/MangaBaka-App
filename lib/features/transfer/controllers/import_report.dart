import 'package:mangabaka_app/features/transfer/controllers/import_review.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/services/readers/csv_text.dart';

/// What an import left out and why, for someone to go through afterwards.
abstract final class ImportReport {
  static List<(String title, String reason)> leftOut(
    ImportReview review,
    ImportOutcome outcome,
  ) => [
    for (final row in review.of(RowKind.notFound))
      (row.entry.title, 'not found'),
    for (final row in review.of(RowKind.failed))
      (row.entry.title, 'could not be looked up'),
    for (final row in review.of(RowKind.choose))
      (row.entry.title, 'several possible series'),
    for (final row in review.of(RowKind.conflict))
      if (!row.isResolved) (row.entry.title, 'conflict not resolved'),
    for (final write in outcome.failed) (write.title, 'refused by MangaBaka'),
    for (final change in outcome.movedOn)
      (change.title, 'changed since the review'),
  ];

  static String csv(ImportReview review, ImportOutcome outcome) => [
    'title,reason',
    for (final (title, reason) in leftOut(review, outcome))
      '${CsvText.cell(title)},${CsvText.cell(reason)}',
  ].join('\n');
}
