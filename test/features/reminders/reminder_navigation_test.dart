import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/collections/screens/work_detail_screen.dart';
import 'package:mangabaka_app/features/home/screens/upcoming_works_screen.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_release_row.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/reminders/models/reminder_series.dart';
import 'package:mangabaka_app/features/reminders/screens/reminder_navigation.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

import '../../support/fake_reminders.dart';
import '../../support/test_app.dart';
import '../home/upcoming_fakes.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() async {
    await setUpEnvironment(const Environment());
    getIt
      ..unregister<ReleaseReminderService>()
      ..registerSingleton<ReleaseReminderService>(
        ReleaseReminderService(
          notifications: FakeReminderNotifications(),
          feed: FakeReleaseFeed([
            work(1, day: '2099-01-05', volume: '7'),
            for (var i = 1; i <= 9; i++)
              work(i + 10, series: i, day: '2099-01-12'),
          ]),
          library: FakeReminderLibrary([
            for (var i = 1; i <= 9; i++)
              ReminderSeries(
                id: '$i',
                state: 'reading',
                title: 'Title $i',
                coverUrl: fakeCover,
              ),
          ]),
          auth: getIt<ProfileAuthService>(),
        ),
        dispose: (s) => s.dispose(),
      );
  });
  tearDown(tearDownEnvironment);

  Future<void> tapNotification(WidgetTester tester, DateTime day) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: app, home: const Scaffold()),
    );
    // Not awaited: with a list it ends once that is closed.
    unawaited(ReminderNavigation.openDay(app.currentContext!, day));
    await settle(tester);
  }

  testWidgets('one volume opens its series', (tester) async {
    await tapNotification(tester, DateTime(2099, 1, 5));
    final page = tester.widget<SeriesDetailScreen>(
      find.byType(SeriesDetailScreen),
    );
    expect(page.series.id, '1');
    expect(page.series.title, 'Series 1');
    await disposeApp(tester);
  });

  testWidgets('several open a list, which stays behind a series', (
    tester,
  ) async {
    await tapNotification(tester, DateTime(2099, 1, 12));
    expect(find.byType(UpcomingReleaseRow), findsWidgets);
    expect(find.text('MONDAY · 12 JAN'), findsOneWidget);

    await tester.tap(find.text('Series 2'));
    await settle(tester);
    expect(
      tester
          .widget<SeriesDetailScreen>(find.byType(SeriesDetailScreen))
          .series
          .id,
      '2',
    );
    Navigator.of(tester.element(find.byType(SeriesDetailScreen))).pop();
    await settle(tester);
    expect(find.byType(UpcomingReleaseRow), findsWidgets);

    await tester.tap(find.text('Paperback').first);
    await settle(tester);
    expect(find.byType(WorkDetailScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a day that is gone opens the calendar', (tester) async {
    await tapNotification(tester, DateTime(2099, 1, 6));
    expect(
      tester
          .widget<UpcomingWorksScreen>(find.byType(UpcomingWorksScreen))
          .onlyLibrary,
      isTrue,
    );
    await disposeApp(tester);
  });
}
