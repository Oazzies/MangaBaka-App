import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/collections/screens/work_detail_screen.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:mangabaka_app/features/series/widgets/tabs/series_works_tab.dart';

import '../../support/test_app.dart';
import '../../support/work_fixtures.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  final works = [
    SeriesWork(
      id: WorkFixtures.fullId,
      seriesTitle: 'Los Diarios de la Boticaria',
      subTitle: '',
      countType: 'main',
      releaseDate: '2024-02-07',
      sequenceString: '1',
      pages: 176,
    ),
  ];

  for (final style in [AppListStyle.comfortable, AppListStyle.compactGrid]) {
    testWidgets('a ${style.name} item opens the work', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await SettingsManager().setWorksListStyle(style);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SeriesWorksTab(works: works, seriesId: '1002'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Volume 1'));
      await settle(tester);

      final screen = tester.widget<WorkDetailScreen>(
        find.byType(WorkDetailScreen),
      );
      expect(screen.workId, WorkFixtures.fullId);
      expect(screen.originSeriesId, '1002');
      await disposeApp(tester);
    });
  }
}
