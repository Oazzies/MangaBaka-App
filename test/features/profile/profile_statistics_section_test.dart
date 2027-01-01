import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/profile/widgets/statistics/profile_statistics_section.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('the heading and its link fit a narrow phone, text ×$scale', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(360, 800),
              textScaler: TextScaler.linear(scale),
            ),
            child: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: ProfileStatisticsSection(
                  totalSeries: 1,
                  chaptersRead: 2,
                  volumesRead: 3,
                  meanScore: 4,
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester
            .getRect(
              find.text(LocalizationService().translate('see_more_stats')),
            )
            .right,
        lessThanOrEqualTo(344),
      );
    });
  }
}
