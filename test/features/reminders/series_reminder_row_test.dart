import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

import '../series/series_detail_harness.dart';

void main() {
  late SeriesDetailFakes fakes;
  final series = Series.fromJson({'id': '123', 'title': 'Title'});
  final row = find.byKey(const ValueKey('series_reminder_row'));

  setUp(() async {
    SettingsManager.resetForTesting();
    fakes = await registerSeriesDetailFakes();
    fakes.auth.isLoggedIn = true;
    getIt<ReleaseReminderService>().init(onOpen: (_) {});
  });
  tearDown(() async {
    getIt<ReleaseReminderService>().dispose();
    await fakes.db.close();
  });

  Future<void> open(WidgetTester tester, {required String state}) async {
    fakes.library.currentEntry = LibraryEntry(
      id: '123',
      state: state,
      series: series,
    );
    tester.view.physicalSize = const Size(500, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: SeriesDetailScreen(series: series)),
    );
    await tester.pumpAndSettle();
  }

  bool isOn(WidgetTester tester) => tester
      .widget<Switch>(find.descendant(of: row, matching: find.byType(Switch)))
      .value;

  testWidgets('the row is there only while reminders are on', (tester) async {
    await open(tester, state: 'reading');
    expect(row, findsNothing);

    await getIt<ReleaseReminderService>().setEnabled(true);
    await tester.pumpAndSettle();
    expect(row, findsOneWidget);
    expect(isOn(tester), isTrue);
  });

  testWidgets('a series can be taken out and put back', (tester) async {
    await getIt<ReleaseReminderService>().setEnabled(true);
    await open(tester, state: 'reading');
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(isOn(tester), isFalse);
    expect(SettingsManager().releaseReminderSeriesOff, {'123'});

    await tester.tap(find.descendant(of: row, matching: find.byType(Switch)));
    await tester.pumpAndSettle();
    expect(isOn(tester), isTrue);
    expect(SettingsManager().releaseReminderSeriesOff, isEmpty);
  });

  testWidgets('a series that is off by default can be added', (tester) async {
    await getIt<ReleaseReminderService>().setEnabled(true);
    await open(tester, state: 'plan_to_read');
    await tester.ensureVisible(row);
    expect(isOn(tester), isFalse);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(isOn(tester), isTrue);
    expect(SettingsManager().releaseReminderSeriesOn, {'123'});
  });
}
