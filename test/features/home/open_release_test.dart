import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_release_card.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/series/widgets/series_detail_error_banner.dart';

import '../../support/fixtures.dart';
import '../../support/test_app.dart';

class _HeldSeries extends SeriesService {
  late Completer<Series> answer;

  @override
  Future<Series> fetchSeries(String id) => (answer = Completer()).future;

  @override
  Future<Series> refreshSeries(String id) => fetchSeries(id);
}

void main() {
  late _HeldSeries series;

  setUpAll(loadAppFonts);
  setUp(() async {
    await setUpEnvironment(const Environment());
    series = _HeldSeries();
    await getIt.unregister<SeriesService>();
    getIt.registerSingleton<SeriesService>(series);
  });
  tearDown(tearDownEnvironment);

  Future<void> tapRelease(WidgetTester tester) async {
    DesktopLayout.debugOverride = false;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 892);
    addTearDown(tester.view.reset);
    await tester.runAsync(
      () => SettingsManager().setDefaultStartPage(AppStartPage.home),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: MainScreen(),
      ),
    );
    await settle(tester);
    final card = find.byType(UpcomingReleaseCard, skipOffstage: false).first;
    await tester.ensureVisible(card);
    await settle(tester);
    await tester.tap(card);
    await settle(tester);
  }

  testWidgets('a release opens at once, not when its series has loaded', (
    tester,
  ) async {
    await tapRelease(tester);
    expect(find.byType(SeriesDetailScreen), findsOneWidget);
    expect(find.textContaining('FRIEREN'), findsWidgets);

    await tester.binding.handlePopRoute();
    await settle(tester);
    MainScreen.setTabIndex(NavTabs.news);
    await settle(tester);
    series.answer.complete(Series.fromSimilarJson(Fixtures.seriesJson(3)));
    await settle(tester);
    expect(find.byType(SeriesDetailScreen), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('a release whose series fails to load can be tried again', (
    tester,
  ) async {
    await tapRelease(tester);
    series.answer.completeError(NetworkException(message: 'offline'));
    await settle(tester);
    expect(find.byType(SeriesDetailErrorBanner), findsOneWidget);
    expect(find.textContaining('FRIEREN'), findsWidgets);

    await tester.tap(find.text(LocalizationService().translate('retry')));
    series.answer.complete(Series.fromSimilarJson(Fixtures.seriesJson(3)));
    await settle(tester);
    expect(find.byType(SeriesDetailErrorBanner), findsNothing);
    await disposeApp(tester);
  });
}
