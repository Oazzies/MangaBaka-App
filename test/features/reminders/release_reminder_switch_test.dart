import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/desktop/screens/settings/desktop_reminder_row.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';
import 'package:mangabaka_app/features/reminders/widgets/release_reminder_switch.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_reminders.dart';

void main() {
  late FakeReminderNotifications system;
  late FakeReminderAuth auth;
  late ReleaseReminderService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    await resetServiceLocator();
    system = FakeReminderNotifications();
    auth = FakeReminderAuth();
    service = fakeReminders(auth: auth, notifications: system)
      ..init(onOpen: (_) {});
    getIt.registerSingleton<ReleaseReminderService>(
      service,
      dispose: (s) => s.dispose(),
    );
  });
  tearDown(resetServiceLocator);

  final layouts = {
    'phone': () => ReleaseReminderSettingsItem(service: service),
    'desktop': () => DesktopReminderRow(service: service),
  };

  for (final MapEntry(key: layout, value: build) in layouts.entries) {
    group(layout, () {
      Future<void> pump(WidgetTester tester) async {
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: build())));
        await tester.pumpAndSettle();
      }

      bool isOn(WidgetTester tester) =>
          tester.widget<Switch>(find.byType(Switch)).value;

      testWidgets('starts off and can be turned on and off', (tester) async {
        await pump(tester);
        expect(isOn(tester), isFalse);
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(isOn(tester), isTrue);
        expect(system.calls, containsAllInOrder(['start', 'ask']));
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(isOn(tester), isFalse);
        expect(system.calls.last, 'cancel all');
      });

      testWidgets('a refused permission leads to the system settings', (
        tester,
      ) async {
        system.allows = false;
        await pump(tester);
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(isOn(tester), isFalse);
        expect(find.text('release_reminders_denied'), findsOneWidget);
        await tester.tap(find.text('SETTINGS'));
        await tester.pumpAndSettle();
        expect(system.calls.last, 'settings');
      });

      testWidgets('is not offered signed out, nor on Linux', (tester) async {
        await pump(tester);
        auth.signIn(false);
        await tester.pumpAndSettle();
        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Divider), findsNothing);

        auth.signIn(true);
        system.supported = false;
        await pump(tester);
        expect(find.byType(Switch), findsNothing);
      });
    });
  }
}
