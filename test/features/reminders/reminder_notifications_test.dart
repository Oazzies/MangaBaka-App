import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/models/upcoming_series.dart';
import 'package:mangabaka_app/features/reminders/models/release_reminder.dart';
import 'package:mangabaka_app/features/reminders/services/reminder_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../home/upcoming_fakes.dart';

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];
  final answers = <String, Object?>{};
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Map<Object?, Object?> argumentsOf(String method) =>
      calls.singleWhere((c) => c.method == method).arguments
          as Map<Object?, Object?>;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
  });

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls.clear();
    answers
      ..clear()
      ..['initialize'] = true;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return answers[call.method];
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(_channel, null);
  });

  ReleaseReminder reminder(List<int> series) => ReleaseReminder(
    day: DateTime(2099, 1, 5),
    volumes: [
      for (final id in series)
        ReminderVolume(
          release: UpcomingRelease([work(id, volume: '7')]),
          series: UpcomingSeries(id: '$id'),
        ),
    ],
  );

  test('supported wherever a notification can be planned', () {
    final system = SystemReminderNotifications();
    final supported = {
      for (final platform in TargetPlatform.values)
        platform: (() {
          debugDefaultTargetPlatformOverride = platform;
          return system.supported;
        })(),
    };
    expect(supported.entries.where((e) => e.value).map((e) => e.key), [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
    ]);
  });

  test('plans nine in the morning, without an exact alarm', () async {
    await SystemReminderNotifications().schedule(reminder([1, 2]));

    final sent = argumentsOf('zonedSchedule');
    expect(sent['id'], 20990105);
    expect(sent['title'], '2 new volumes are out');
    expect(sent['body'], 'Series 1 Vol. 7, Series 2 Vol. 7');
    expect(sent['payload'], DateTime(2099, 1, 5).toIso8601String());
    expect(sent['timeZoneName'], 'Etc/UTC');
    expect(
      DateTime.parse('${sent['scheduledDateTime']}Z').toLocal(),
      DateTime(2099, 1, 5, 9),
    );
    final details = sent['platformSpecifics']! as Map;
    expect(details['scheduleMode'], 'inexactAllowWhileIdle');
    expect(details['channelId'], 'release_reminders');
    expect(details['channelName'], 'Release Reminders');
    expect(
      (details['styleInformation'] as Map)['bigText'],
      'Series 1 Vol. 7\nSeries 2 Vol. 7',
    );
  });

  test('a tap gives the day, a foreign payload nothing', () async {
    final opened = <DateTime>[];
    await SystemReminderNotifications().start(opened.add);
    expect(argumentsOf('initialize')['defaultIcon'], 'ic_notification');

    Future<void> tap(String payload) => messenger.handlePlatformMessage(
      _channel.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('didReceiveNotificationResponse', {
          'notificationId': 1,
          'payload': payload,
          'notificationResponseType': 0,
        }),
      ),
      null,
    );
    await tap(DateTime(2099, 1, 5).toIso8601String());
    await tap(jsonEncode({'other': true}));
    expect(opened, [DateTime(2099, 1, 5)]);
  });

  test('a notification that starts the app is opened once', () async {
    answers['getNotificationAppLaunchDetails'] = {
      'notificationLaunchedApp': true,
      'notificationResponse': {
        'notificationId': 1,
        'payload': DateTime(2099, 1, 5).toIso8601String(),
        'notificationResponseType': 0,
      },
    };
    final opened = <DateTime>[];
    final system = SystemReminderNotifications();
    await system.start(opened.add);
    await system.start(opened.add);
    expect(opened, [DateTime(2099, 1, 5)]);
  });

  test('Windows opens a tap once, with the window in front', () async {
    const window = MethodChannel('window_manager');
    final windowCalls = <String>[];
    messenger.setMockMethodCallHandler(window, (call) async {
      windowCalls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(window, null));
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    FlutterLocalNotificationsPlatform.instance = _LaunchedWindows();
    final opened = <DateTime>[];
    await SystemReminderNotifications().start(opened.add);
    expect(opened, [DateTime(2099, 1, 5)]);
    expect(windowCalls, ['focus']);
  });

  test('a failed start can be tried again', () async {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      throw PlatformException(code: 'no icon');
    });
    final system = SystemReminderNotifications();
    await expectLater(system.start((_) {}), throwsA(isA<PlatformException>()));
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return call.method == 'initialize' ? true : null;
    });
    await system.start((_) {});
    expect(calls.first.method, 'initialize');
  });

  test('reads the permission, and no answer means no', () async {
    final system = SystemReminderNotifications();
    expect(await system.isAllowed(), isFalse);
    expect(await system.askPermission(), isFalse);
    answers['areNotificationsEnabled'] = true;
    answers['requestNotificationsPermission'] = true;
    expect(await system.isAllowed(), isTrue);
    expect(await system.askPermission(), isTrue);
  });

  test('lists and cancels by day', () async {
    answers['pendingNotificationRequests'] = [
      {'id': 20990105, 'title': '', 'body': '', 'payload': ''},
    ];
    final system = SystemReminderNotifications();
    expect(await system.pending(), {20990105});
    await system.cancel(20990105);
    await system.cancelAll();
    expect(argumentsOf('cancel')['id'], 20990105);
    expect(calls.last.method, 'cancelAll');
  });
}

/// The real plugin gives the launching tap to the callback and to whoever asks for it.
class _LaunchedWindows extends FlutterLocalNotificationsWindows {
  final _tap = NotificationResponse(
    notificationResponseType: NotificationResponseType.selectedNotification,
    payload: DateTime(2099, 1, 5).toIso8601String(),
  );

  @override
  Future<bool> initialize({
    required WindowsInitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
  }) async {
    onDidReceiveNotificationResponse?.call(_tap);
    return true;
  }

  @override
  Future<NotificationAppLaunchDetails?>
  getNotificationAppLaunchDetails() async =>
      NotificationAppLaunchDetails(true, notificationResponse: _tap);
}
