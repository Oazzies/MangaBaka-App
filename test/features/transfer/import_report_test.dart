import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_report.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/models/series_match.dart';

import 'support/sample_review.dart';

void main() {
  test('names everything that was left out, and why', () {
    final review = sampleReview(conflicts: 5);
    addTearDown(review.dispose);
    review
      ..setMatch(2, const SeriesMatch.notFound())
      ..setMatch(3, const SeriesMatch.failed())
      ..setSkipped(review.rows[4], true)
      ..chooseSide(review.rows[0], Side.imported);

    const outcome = ImportOutcome(
      backupId: 'b',
      movedOn: [
        ImportChange(seriesId: 1, title: 'A, B', values: EntryValues.empty),
      ],
    );
    expect(ImportReport.leftOut(review, outcome), [
      ('Series 3', 'not found'),
      ('Series 4', 'could not be looked up'),
      (review.rows[1].entry.title, 'conflict not resolved'),
      ('A, B', 'changed since the review'),
    ]);
    expect(
      ImportReport.csv(review, outcome).split('\n').last,
      '"A, B",changed since the review',
    );
  });
}
