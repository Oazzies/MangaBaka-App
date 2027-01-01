import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/reminders/models/release_reminder.dart';
import 'package:mangabaka_app/features/reminders/services/reminder_text.dart';
import 'package:path/path.dart' as p;
import 'package:timezone/timezone.dart' as tz;
import 'package:window_manager/window_manager.dart';

/// The system's notifications, as far as reminders need them.
abstract interface class ReminderNotifications {
  /// Whether this system can show a notification while the app is closed.
  bool get supported;

  /// [onOpen] gets the day of a tapped notification, also of the one that started the app.
  Future<void> start(void Function(DateTime day) onOpen);

  Future<bool> isAllowed();
  Future<bool> askPermission();
  Future<void> openSystemSettings();

  Future<Set<int>> pending();
  Future<void> schedule(ReleaseReminder reminder);
  Future<void> cancel(int id);

  /// The planned ones and those already on screen.
  Future<void> cancelAll();
}

class SystemReminderNotifications implements ReminderNotifications {
  static const String _channel = 'release_reminders';

  // Both are also in msix_config (pubspec.yaml); a change orphans what is already planned.
  static const String _windowsAppId = 'dev.oazzies.mangabaka';
  static const String _windowsGuid = '06c85aaa-277d-42da-97ed-e729b0a1c723';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _started;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();
  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation();
  MacOSFlutterLocalNotificationsPlugin? get _macOS =>
      _plugin.resolvePlatformSpecificImplementation();

  /// Linux has no way to plan a notification for later.
  @override
  bool get supported => switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => true,
    TargetPlatform.linux || TargetPlatform.fuchsia => false,
  };

  @override
  Future<void> start(void Function(DateTime day) onOpen) async {
    try {
      await (_started ??= _start(onOpen));
    } catch (_) {
      _started = null;
      rethrow;
    }
  }

  Future<void> _start(void Function(DateTime day) onOpen) async {
    void open(NotificationResponse? response) {
      final day = DateTime.tryParse(response?.payload ?? '');
      if (day == null) return;
      unawaited(_bringForward());
      onOpen(day);
    }

    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
    );
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('ic_notification'),
        iOS: darwin,
        macOS: darwin,
        windows: WindowsInitializationSettings(
          appName: 'MangaBaka',
          appUserModelId: _windowsAppId,
          guid: _windowsGuid,
          groupName: _channel,
          iconPath: p.join(
            p.dirname(Platform.resolvedExecutable),
            'data',
            'flutter_assets',
            'assets',
            'mangabaka512.png',
          ),
        ),
      ),
      onDidReceiveNotificationResponse: open,
    );
    // There the callback above gets the tap that started the app as well.
    if (defaultTargetPlatform == TargetPlatform.windows) return;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      open(launch?.notificationResponse);
    }
  }

  /// Windows hands a tapped notification to the running app without showing its window.
  Future<void> _bringForward() async {
    if (defaultTargetPlatform != TargetPlatform.windows) return;
    try {
      // Restores a minimized window by itself.
      await windowManager.focus();
    } catch (e, st) {
      LoggingService.logger.warning('Window not brought forward', e, st);
    }
  }

  @override
  Future<bool> isAllowed() async =>
      switch (defaultTargetPlatform) {
        TargetPlatform.android => await _android?.areNotificationsEnabled(),
        TargetPlatform.iOS => (await _ios?.checkPermissions())?.isEnabled,
        TargetPlatform.macOS => (await _macOS?.checkPermissions())?.isEnabled,
        _ => true,
      } ??
      false;

  @override
  Future<bool> askPermission() async =>
      switch (defaultTargetPlatform) {
        TargetPlatform.android =>
          await _android?.requestNotificationsPermission(),
        TargetPlatform.iOS => await _ios?.requestPermissions(
          alert: true,
          sound: true,
        ),
        TargetPlatform.macOS => await _macOS?.requestPermissions(
          alert: true,
          sound: true,
        ),
        _ => true,
      } ??
      false;

  @override
  Future<void> openSystemSettings() => _plugin.openAppNotificationSettings();

  @override
  Future<Set<int>> pending() async => {
    for (final request in await _plugin.pendingNotificationRequests())
      request.id,
  };

  @override
  Future<void> schedule(ReleaseReminder reminder) {
    final text = ReminderText.of(reminder);
    return _plugin.zonedSchedule(
      id: reminder.id,
      title: text.title,
      body: text.body,
      // The moment itself counts, so the zone it is written in does not.
      scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
      // Exact alarms are for clocks and calendars; Google Play rejects them elsewhere.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: reminder.day.toIso8601String(),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel,
          LocalizationService().translate('release_reminders'),
          styleInformation: BigTextStyleInformation(text.lines.join('\n')),
        ),
        iOS: const DarwinNotificationDetails(),
        macOS: const DarwinNotificationDetails(),
        windows: const WindowsNotificationDetails(),
      ),
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}
