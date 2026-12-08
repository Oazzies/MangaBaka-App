import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/widgets/app_bar/series_banner_background.dart';

import 'series_detail_harness.dart';

void main() {
  late SeriesDetailFakes fakes;

  setUp(() async {
    fakes = await registerSeriesDetailFakes();
  });

  tearDown(() async {
    await fakes.db.close();
  });

  testWidgets('scrolling does not rebuild the banner', (tester) async {
    final series = Series.fromJson({
      'id': '123',
      'title': 'Long',
      'description': List.filled(200, 'word').join(' '),
    });
    fakes.series.seriesResponse = series;
    tester.view.physicalSize = const Size(500, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: SeriesDetailScreen(series: series)),
    );
    await tester.pumpAndSettle();

    SeriesBannerBackground banner() => tester.widget<SeriesBannerBackground>(
      find.byType(SeriesBannerBackground),
    );
    final before = banner();

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -60));
    await tester.pump();

    expect(banner(), same(before));
  });
}
