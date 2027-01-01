import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_keys.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/reminders/models/release_reminder.dart';
import 'package:mangabaka_app/features/reminders/models/reminder_series.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_reminders.dart';
import '../home/upcoming_fakes.dart';

/// New Year's Day at noon, with three series in the library and a release for each.
class ReminderPhone {
  static final earlier = ReleaseReminder(
    day: DateTime(2099, 1, 5),
    volumes: const [],
  );

  FakeReminderNotifications system = FakeReminderNotifications();
  final feed = FakeReleaseFeed([
    work(1, day: '2099-01-05'),
    work(2, day: '2099-01-12'),
    work(3, day: '2099-01-12'),
  ]);
  final library = FakeReminderLibrary(const [
    ReminderSeries(id: '1', state: 'reading'),
    ReminderSeries(id: '2', state: 'paused'),
    ReminderSeries(id: '3', state: 'dropped'),
  ]);
  final auth = FakeReminderAuth();
  DateTime now = DateTime(2099, 1, 1, 12);
  final List<DateTime> opened = [];

  Future<void> startWith({required bool on}) async {
    SharedPreferences.setMockInitialValues({SettingsKeys.releaseReminders: on});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
  }

  ReleaseReminderService build() {
    final service = ReleaseReminderService(
      notifications: system,
      feed: feed,
      library: library,
      auth: auth,
      now: () => now,
    )..init(onOpen: opened.add);
    addTearDown(service.dispose);
    return service;
  }

  Future<ReleaseReminderService> started(WidgetTester tester) async {
    final service = build();
    await tester.pump();
    await tester.pump(ReleaseReminderService.settleTime);
    return service;
  }
}

void resumeApp() {
  final binding = TestWidgetsFlutterBinding.instance;
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    binding.handleAppLifecycleStateChanged(state);
  }
}
