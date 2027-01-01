import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/reminders/models/release_reminder.dart';
import 'package:mangabaka_app/features/reminders/models/reminder_series.dart';
import 'package:mangabaka_app/features/reminders/services/release_feed.dart';
import 'package:mangabaka_app/features/reminders/services/release_reminder_service.dart';
import 'package:mangabaka_app/features/reminders/services/reminder_library.dart';
import 'package:mangabaka_app/features/reminders/services/reminder_notifications.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

/// A phone: keeps what is planned, and shows nothing.
class FakeReminderNotifications implements ReminderNotifications {
  @override
  bool supported;

  /// What the user answers, and what the system settings say after that.
  bool allows;
  bool failSchedule = false;
  bool failCancel = false;

  /// The day of the notification that starts the app.
  DateTime? launchedBy;

  final Map<int, ReleaseReminder> planned = {};
  final List<String> calls = [];
  void Function(DateTime day)? open;

  FakeReminderNotifications({this.supported = true, this.allows = true});

  @override
  Future<void> start(void Function(DateTime day) onOpen) async {
    if (open != null) return;
    calls.add('start');
    open = onOpen;
    if (launchedBy case final day?) onOpen(day);
  }

  @override
  Future<bool> isAllowed() async => allows;

  @override
  Future<bool> askPermission() async {
    calls.add('ask');
    return allows;
  }

  @override
  Future<void> openSystemSettings() async => calls.add('settings');

  @override
  Future<Set<int>> pending() async => planned.keys.toSet();

  @override
  Future<void> schedule(ReleaseReminder reminder) async {
    if (failSchedule) throw StateError('no alarms');
    calls.add('schedule ${reminder.id}');
    planned[reminder.id] = reminder;
  }

  @override
  Future<void> cancel(int id) async {
    calls.add('cancel $id');
    planned.remove(id);
  }

  @override
  Future<void> cancelAll() async {
    if (failCancel) throw StateError('no alarms');
    calls.add('cancel all');
    planned.clear();
  }
}

class FakeReleaseFeed extends Fake implements ReleaseFeed {
  List<SeriesWork> works;
  int loads = 0;

  /// Holds [latest] back until it completes.
  Completer<void>? gate;

  FakeReleaseFeed([this.works = const []]);

  @override
  Future<List<SeriesWork>> stored() async => works;

  @override
  Future<List<SeriesWork>> latest({bool Function()? isWanted}) async {
    loads++;
    await gate?.future;
    return works;
  }

  @override
  void dispose() {}
}

class FakeReminderLibrary extends Fake implements ReminderLibrary {
  // ignore: close_sinks, it lives as long as the test
  final StreamController<void> changed = StreamController.broadcast();
  Map<String, ReminderSeries> series;

  FakeReminderLibrary([List<ReminderSeries> series = const []])
    : series = {for (final s in series) s.id: s};

  @override
  Future<Map<String, ReminderSeries>> load() async => series;

  @override
  Stream<void> get changes => changed.stream;
}

class FakeReminderAuth extends Fake
    with ChangeNotifier
    implements ProfileAuthService {
  @override
  bool isLoggedIn;

  FakeReminderAuth({this.isLoggedIn = true});

  void signIn(bool value) {
    isLoggedIn = value;
    notifyListeners();
  }
}

ReleaseReminderService fakeReminders({
  required ProfileAuthService auth,
  FakeReminderNotifications? notifications,
}) => ReleaseReminderService(
  notifications: notifications ?? FakeReminderNotifications(),
  feed: FakeReleaseFeed(),
  library: FakeReminderLibrary(),
  auth: auth,
);
