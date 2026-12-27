import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/models/series_match.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_row_sheet.dart';

import '../../support/test_app.dart';
import 'support/sample_review.dart';

Series _rated(int id, String rating) => Series.fromJson({
  'id': id,
  'title': 'Series $id',
  'state': 'active',
  'content_rating': rating,
});

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Finder candidate(int id) => find.byKey(ValueKey('candidate_$id'));

  Future<ImportRow> open(WidgetTester tester, SeriesMatch match) async {
    final shown = review(const [ImportEntry('Series')], match: false)
      ..setMatch(0, match);
    final search = SeriesSearchService();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Material(
          child: ImportRowSheet(
            review: shown,
            row: shown.rows.single,
            sourceName: 'MyAnimeList',
            search: search,
          ),
        ),
      ),
    );
    await tester.pump();
    return shown.rows.single;
  }

  testWidgets('blurs suggestions the content preferences leave out', (
    tester,
  ) async {
    await open(
      tester,
      SeriesMatch.choose([_rated(1, 'safe'), _rated(2, 'pornographic')]),
    );

    bool blurred(int id) => tester
        .widget<MbCover>(
          find.descendant(of: candidate(id), matching: find.byType(MbCover)),
        )
        .blurred;
    expect(blurred(1), isFalse);
    expect(blurred(2), isTrue);
  });

  testWidgets('choosing a series leaves every series where it was', (
    tester,
  ) async {
    final row = await open(
      tester,
      SeriesMatch.found(
        series(3),
        candidates: [for (var id = 1; id <= 3; id++) series(id)],
      ),
    );
    List<double> tops() => [
      for (var id = 1; id <= 3; id++) tester.getTopLeft(candidate(id)).dy,
    ];
    final before = tops();
    expect(
      before.first,
      greaterThan(before.last),
      reason: 'the match is first',
    );

    await tester.tap(candidate(2));
    await tester.pumpAndSettle();
    expect(row.series?.id, '2');
    expect(tops(), before);
  });
}
