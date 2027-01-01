import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';

import '../../support/fake_reminders.dart';
import 'reminder_phone.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReminderPhone phone;
  final settings = SettingsManager();

  setUp(() async {
    phone = ReminderPhone();
    await phone.startWith(on: true);
  });

  testWidgets(
    'turning it off drops what was planned, also right after a start',
    (tester) async {
      final service = phone.build();
      phone.system.planned[20990105] = ReminderPhone.earlier;
      await tester.pump();
      unawaited(service.setEnabled(false));
      await tester.pump();
      expect(service.enabled, isFalse);
      expect(phone.system.planned, isEmpty);
      await tester.pump(const Duration(minutes: 1));
      expect(phone.system.planned, isEmpty);
    },
  );

  group('when the system could not drop them', () {
    Future<void> failToSwitchOff(WidgetTester tester) async {
      await phone.started(tester);
      phone.system.failCancel = true;
      await settings.setReleaseReminders(false);
      await tester.pump();
      expect(phone.system.planned, hasLength(2));
      phone.system.failCancel = false;
    }

    testWidgets('coming back to the app does', (tester) async {
      await failToSwitchOff(tester);
      resumeApp();
      await tester.pump(ReleaseReminderService.settleTime);
      expect(phone.system.planned, isEmpty);

      phone.system.calls.clear();
      resumeApp();
      await tester.pump(ReleaseReminderService.settleTime);
      expect(phone.system.calls, isEmpty);
    });

    testWidgets('the next start does', (tester) async {
      await failToSwitchOff(tester);
      final next = FakeReminderNotifications()
        ..planned.addAll(phone.system.planned);
      phone.system = next;
      SettingsManager.resetForTesting();
      await settings.init();
      await phone.started(tester);
      expect(next.planned, isEmpty);

      next.calls.clear();
      await phone.started(tester);
      expect(next.calls, isEmpty);
    });
  });

  testWidgets('signing out drops what was planned, signing in plans it again', (
    tester,
  ) async {
    final service = await phone.started(tester);
    phone.auth.signIn(false);
    await tester.pump();
    expect(service.available, isFalse);
    expect(phone.system.planned, isEmpty);
    expect(phone.system.calls.last, 'cancel all');

    phone.auth.signIn(true);
    await tester.pump();
    expect(phone.system.planned, hasLength(2));
  });

  testWidgets(
    'signing out while the release list loads leaves nothing behind',
    (tester) async {
      phone.build();
      phone.feed.gate = Completer();
      await tester.pump(ReleaseReminderService.settleTime);
      expect(phone.feed.loads, 1);
      phone.auth.signIn(false);
      phone.feed.gate!.complete();
      await tester.pump();
      expect(phone.system.planned, isEmpty);
      expect(
        phone.system.calls.where((c) => c.startsWith('schedule')),
        isEmpty,
      );
    },
  );
}
