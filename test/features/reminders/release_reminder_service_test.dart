import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/reminders/models/reminder_series.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';

import '../home/upcoming_fakes.dart';
import 'reminder_phone.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReminderPhone phone;
  final settings = SettingsManager();

  setUp(() async {
    phone = ReminderPhone();
    await phone.startWith(on: true);
  });

  testWidgets('does nothing at all while it is switched off', (tester) async {
    await phone.startWith(on: false);
    final service = await phone.started(tester);
    phone.auth.signIn(false);
    phone.auth.signIn(true);
    phone.library.changed.add(null);
    await tester.pump(const Duration(minutes: 1));
    expect(service.available, isTrue);
    expect(service.enabled, isFalse);
    expect(phone.system.calls, isEmpty);
    expect(phone.feed.loads, 0);
  });

  testWidgets('is never there on a system that cannot plan ahead', (
    tester,
  ) async {
    phone.system.supported = false;
    final service = await phone.started(tester);
    expect(service.available, isFalse);
    expect(service.enabled, isFalse);
    expect(phone.system.calls, isEmpty);
  });

  testWidgets('plans the release days once the start has settled', (
    tester,
  ) async {
    final service = phone.build();
    await tester.pump(const Duration(seconds: 1));
    expect(service.enabled, isTrue);
    expect(phone.feed.loads, 0);
    await tester.pump(ReleaseReminderService.settleTime);
    expect(phone.system.planned.keys, [20990105, 20990112]);
  });

  testWidgets('turning it on asks for permission and plans', (tester) async {
    await phone.startWith(on: false);
    final service = await phone.started(tester);
    var allowed = false;
    unawaited(service.setEnabled(true).then((v) => allowed = v));
    await tester.pump();
    expect(allowed, isTrue);
    expect(service.enabled, isTrue);
    expect(phone.system.calls.take(2), ['start', 'ask']);
    expect(phone.system.planned, hasLength(2));
  });

  testWidgets('without permission it stays off until the system allows it', (
    tester,
  ) async {
    await phone.startWith(on: false);
    phone.system.allows = false;
    final service = await phone.started(tester);
    var told = 0;
    service.addListener(() => told++);
    bool? allowed;
    unawaited(service.setEnabled(true).then((v) => allowed = v));
    await tester.pump();
    expect(allowed, isFalse);
    expect(service.enabled, isFalse);
    expect(phone.system.planned, isEmpty);

    phone.system.allows = true;
    told = 0;
    resumeApp();
    await tester.pump(ReleaseReminderService.settleTime);
    expect(service.enabled, isTrue);
    expect(told, greaterThan(0));
    expect(phone.system.planned, hasLength(2));
  });

  testWidgets('a library change moves the plan along, once it has settled', (
    tester,
  ) async {
    await phone.started(tester);
    phone.system.calls.clear();
    phone.library.series = {
      '3': const ReminderSeries(id: '3', state: 'reading'),
    };
    phone.library.changed.add(null);
    await tester.pump(const Duration(seconds: 2));
    phone.library.changed.add(null);
    await tester.pump(const Duration(seconds: 2));
    expect(phone.system.calls, isEmpty);
    await tester.pump(const Duration(seconds: 1));
    expect(phone.system.calls, ['cancel 20990105', 'schedule 20990112']);
    expect(phone.system.planned[20990112]!.volumes.single.series.id, '3');
  });

  testWidgets('a moved date moves the reminder', (tester) async {
    await phone.started(tester);
    phone.feed.works = [work(1, day: '2099-01-19')];
    resumeApp();
    await tester.pump(ReleaseReminderService.settleTime);
    expect(phone.system.planned.keys, [20990119]);
  });

  testWidgets('an unchanged plan is left alone', (tester) async {
    await phone.started(tester);
    phone.system.calls.clear();
    resumeApp();
    await tester.pump(ReleaseReminderService.settleTime);
    expect(phone.feed.loads, 2);
    expect(phone.system.calls, isEmpty);
  });

  testWidgets('a day that has started is not planned, nor taken back', (
    tester,
  ) async {
    phone.now = DateTime(2099, 1, 5, 9, 20);
    phone.build();
    phone.system.planned[20990105] = ReminderPhone.earlier;
    await tester.pump(ReleaseReminderService.settleTime);
    expect(phone.system.calls, ['start', 'schedule 20990112']);
    expect(phone.system.planned.keys, containsAll([20990105, 20990112]));
  });

  testWidgets('the switch of one series follows its state until it is used', (
    tester,
  ) async {
    final service = await phone.started(tester);
    expect(service.isOnFor('1', 'reading'), isTrue);
    expect(service.isOnFor('3', 'dropped'), isFalse);

    unawaited(service.setFor('1', 'reading', false));
    unawaited(service.setFor('3', 'dropped', true));
    await tester.pump();
    expect(service.isOnFor('1', 'reading'), isFalse);
    expect(service.isOnFor('3', 'completed'), isTrue);
    expect(phone.system.planned.keys, [20990112]);
    expect(phone.system.planned[20990112]!.volumes, hasLength(2));

    unawaited(service.setFor('1', 'reading', true));
    await tester.pump();
    expect(settings.releaseReminderSeriesOn, {'3'});
    expect(settings.releaseReminderSeriesOff, isEmpty);
    expect(service.isOnFor('1', 'completed'), isFalse);
  });

  testWidgets('a failure is tried again with the next change', (tester) async {
    phone.system.failSchedule = true;
    await phone.started(tester);
    expect(phone.system.planned, isEmpty);
    phone.system.failSchedule = false;
    resumeApp();
    await tester.pump(ReleaseReminderService.settleTime);
    expect(phone.system.planned, hasLength(2));
  });

  testWidgets('tells which day a notification opens, also at a cold start', (
    tester,
  ) async {
    phone.system.launchedBy = DateTime(2099, 1, 5);
    await phone.started(tester);
    expect(phone.opened, [DateTime(2099, 1, 5)]);
    phone.system.open!(DateTime(2099, 1, 12));
    expect(phone.opened.last, DateTime(2099, 1, 12));
  });

  test('looks a day up after it has passed', () async {
    final service = phone.build();
    phone.now = DateTime(2099, 1, 9);
    final reminder = await service.reminderOn(DateTime(2099, 1, 5));
    expect(reminder!.volumes.single.series.id, '1');
    expect(await service.reminderOn(DateTime(2099, 1, 6)), isNull);
  });
}
