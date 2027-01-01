import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/home/widgets/home_trending_banner.dart';
import 'package:mangabaka_app/features/home/widgets/home_trending_section.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:shared_preferences/shared_preferences.dart';

Series _series(int rank) => Series.fromJson({
  'id': '$rank',
  'title': 'Trending $rank',
  'state': 'active',
  'type': 'manga',
  'content_rating': 'safe',
});

void main() {
  setUp(() async {
    await resetServiceLocator();
    setupServiceLocator();
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
  });

  Widget harness({
    required List<Series> series,
    required bool loading,
    VoidCallback? onRetry,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: HomeTrendingSection(
            series: series,
            loading: loading,
            selectedType: null,
            window: 7,
            onTypeChanged: (_) {},
            onWindowChanged: (_) {},
            onRetry: onRetry,
          ),
        ),
      ),
    );
  }

  Finder slide(int rank) => find.text('TRENDING $rank').hitTestable();

  Future<void> dwell(WidgetTester tester) async {
    await tester.pump(HomeTrendingBanner.dwell);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> close(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('a filter reload keeps the banner on screen', (tester) async {
    final series = [_series(1), _series(2)];
    await tester.pumpWidget(harness(series: series, loading: false));
    await tester.pump(const Duration(seconds: 1));
    final idle = tester.getSize(find.byType(HomeTrendingSection));
    expect(slide(1), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await tester.pumpWidget(harness(series: series, loading: true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(slide(1), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.getSize(find.byType(HomeTrendingSection)), idle);
    await close(tester);
  });

  testWidgets('the banner turns by itself and starts over after the last', (
    tester,
  ) async {
    await tester.pumpWidget(
      harness(series: [_series(1), _series(2)], loading: false),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(slide(1), findsOneWidget);
    await dwell(tester);
    expect(slide(1), findsNothing);
    expect(slide(2), findsOneWidget);
    await dwell(tester);
    expect(slide(1), findsOneWidget);
    await close(tester);
  });

  testWidgets('it turns both ways by hand, and stays there', (tester) async {
    await tester.pumpWidget(
      harness(series: [for (var i = 1; i < 4; i++) _series(i)], loading: false),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1500);
    await tester.pumpAndSettle();
    expect(slide(3), findsOneWidget);
    await dwell(tester);
    expect(slide(3), findsOneWidget);
    await close(tester);
  });

  testWidgets('reduced motion leaves the turning to the reader', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await tester.pumpWidget(
      harness(series: [_series(1), _series(2)], loading: false),
    );
    await tester.pump(const Duration(seconds: 1));
    await dwell(tester);
    expect(slide(1), findsOneWidget);
    await close(tester);
  });

  testWidgets('a filter with no results keeps the banner height', (
    tester,
  ) async {
    await tester.pumpWidget(harness(series: [_series(1)], loading: false));
    await tester.pump(const Duration(seconds: 1));
    final filled = tester.getSize(find.byType(HomeTrendingSection));

    await tester.pumpWidget(harness(series: const [], loading: false));
    await tester.pump();
    expect(find.text('no_results'), findsOneWidget);
    expect(tester.getSize(find.byType(HomeTrendingSection)), filled);
  });

  testWidgets('a failed load has a Retry and keeps the banner height', (
    tester,
  ) async {
    await tester.pumpWidget(harness(series: [_series(1)], loading: false));
    await tester.pump(const Duration(seconds: 1));
    final filled = tester.getSize(find.byType(HomeTrendingSection));

    var retries = 0;
    await tester.pumpWidget(
      harness(series: const [], loading: false, onRetry: () => retries++),
    );
    await tester.pump();
    expect(find.text('no_results'), findsNothing);
    expect(find.text('failed_to_load'), findsOneWidget);
    expect(tester.getSize(find.byType(HomeTrendingSection)), filled);
    await tester.tap(find.text('RETRY'));
    expect(retries, 1);
  });
}
