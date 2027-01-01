import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/reminders/models/release_reminder.dart';
import 'package:mangabaka_app/features/reminders/models/reminder_rules.dart';
import 'package:mangabaka_app/features/reminders/services/release_feed.dart';
import 'package:mangabaka_app/features/reminders/services/reminder_library.dart';
import 'package:mangabaka_app/features/reminders/services/reminder_notifications.dart';
import 'package:mangabaka_app/features/reminders/services/reminder_planner.dart';
import 'package:mangabaka_app/features/reminders/services/reminder_text.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

/// Hands the system a notification for every release day ahead, and keeps those in step with
/// the library, the settings and the release dates while the app is open.
class ReleaseReminderService extends ChangeNotifier {
  static final _logger = LoggingService.logger;

  /// Lets the screen that is opening load first, and a library sync finish its writes.
  static const Duration settleTime = Duration(seconds: 3);

  final ReminderNotifications _notifications;
  final ReleaseFeed _feed;
  final ReminderLibrary _library;
  final ProfileAuthService _auth;
  final SettingsManager _settings = SettingsManager();
  final DateTime Function() _now;

  void Function(DateTime day) _onOpen = (_) {};
  StreamSubscription<void>? _libraryChanges;
  AppLifecycleListener? _lifecycle;
  Timer? _timer;
  String? _seenSettings;
  bool _allowed = false;

  Future<void>? _syncing;
  bool _syncAgain = false;

  /// What the system was last given; null while that is unknown.
  String? _planned;
  static const String _cleared = 'cleared';

  ReleaseReminderService({
    required ReminderNotifications notifications,
    required ReleaseFeed feed,
    required ReminderLibrary library,
    required ProfileAuthService auth,
    DateTime Function()? now,
  }) : _notifications = notifications,
       _feed = feed,
       _library = library,
       _auth = auth,
       _now = now ?? DateTime.now;

  bool get available => _notifications.supported && _auth.isLoggedIn;

  bool get enabled => available && _settings.releaseReminders && _allowed;

  bool get _wanted => available && _settings.releaseReminders;

  bool get _mayHavePlanned =>
      _settings.releaseReminders || _settings.releaseRemindersPlanned;

  ReminderRules get _rules => ReminderRules(
    seriesOn: _settings.releaseReminderSeriesOn,
    seriesOff: _settings.releaseReminderSeriesOff,
    allowedRatings: {
      for (final r in _settings.contentPreferences)
        if (r.isNotEmpty) r,
    },
    blurredRatings: _settings.blurredContentRatings.toSet(),
  );

  void init({required void Function(DateTime day) onOpen}) {
    if (!_notifications.supported) return;
    _onOpen = onOpen;
    _seenSettings = _settingsInUse();
    _settings.addListener(_settingsChanged);
    _auth.addListener(_changed);
    LocalizationService().addListener(_languageChanged);
    _libraryChanges = _library.changes.listen((_) => _syncLater());
    _lifecycle = AppLifecycleListener(onResume: _resumed);
    if (_mayHavePlanned) {
      unawaited(_begin());
    } else {
      _planned = _cleared;
    }
  }

  Future<void> _start() => _notifications.start((day) => _onOpen(day));

  Future<void> _begin() async {
    try {
      await _start();
      await _checkPermission();
    } catch (e, st) {
      _logger.warning('Release reminders could not start', e, st);
    }
    _syncLater();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle?.dispose();
    unawaited(_libraryChanges?.cancel());
    LocalizationService().removeListener(_languageChanged);
    _auth.removeListener(_changed);
    _settings.removeListener(_settingsChanged);
    _feed.dispose();
    super.dispose();
  }

  /// Returns whether the system lets the app notify. The choice is kept when it does not, so
  /// allowing it in the system settings later is enough.
  Future<bool> setEnabled(bool value) async {
    if (value) {
      try {
        await _start();
        _allowed = await _notifications.askPermission();
      } catch (e, st) {
        _logger.warning('Notification permission not asked', e, st);
        _allowed = false;
      }
    }
    final unchanged = _settings.releaseReminders == value;
    await _settings.setReleaseReminders(value);
    if (unchanged) _changed();
    return !value || _allowed;
  }

  Future<void> openSystemSettings() => _notifications.openSystemSettings();

  bool isOnFor(String seriesId, String state) =>
      _rules.isOnFor(seriesId, state);

  Future<void> setFor(String seriesId, String state, bool value) =>
      _settings.setReleaseReminderFor(
        seriesId,
        value == ReminderRules.isOnByDefault(state) ? null : value,
      );

  /// What the notification of [day] was about, from what the device holds.
  Future<ReleaseReminder?> reminderOn(DateTime day) async {
    final plan = await _plan(await _feed.stored(), from: day);
    final first = plan.firstOrNull;
    return first != null && first.day == day ? first : null;
  }

  String _settingsInUse() => [
    _settings.releaseReminders,
    _settings.releaseReminderSeriesOn,
    _settings.releaseReminderSeriesOff,
    _settings.contentPreferences,
    _settings.blurredContentRatings,
  ].toString();

  void _settingsChanged() {
    final current = _settingsInUse();
    if (current == _seenSettings) return;
    _seenSettings = current;
    _changed();
  }

  void _languageChanged() => unawaited(sync());

  void _changed() {
    notifyListeners();
    unawaited(sync());
  }

  Future<void> _resumed() async {
    if (!_mayHavePlanned) return;
    try {
      await _checkPermission();
    } catch (e, st) {
      _logger.warning('Notification permission not read', e, st);
    }
    _syncLater();
  }

  Future<void> _checkPermission() async {
    final allowed = await _notifications.isAllowed();
    if (allowed == _allowed) return;
    _allowed = allowed;
    notifyListeners();
  }

  void _syncLater() {
    _timer?.cancel();
    _timer = Timer(settleTime, sync);
  }

  /// One pass at a time; a change during a pass gets another one after it.
  Future<void> sync() {
    _syncAgain = true;
    return _syncing ??= _drain().whenComplete(() => _syncing = null);
  }

  Future<void> _drain() async {
    while (_syncAgain) {
      _syncAgain = false;
      try {
        await _syncOnce();
      } catch (e, st) {
        _planned = null;
        _logger.warning('Release reminders not updated', e, st);
      }
    }
  }

  Future<void> _syncOnce() async {
    if (!_wanted) return _clear();
    if (!_allowed) return;
    final works = await _feed.latest(isWanted: () => _wanted);
    final now = _now();
    final plan = await _plan(works, from: now);
    if (!enabled) return;

    // A moment of margin: the system refuses a time that has passed by the time it is asked.
    final soon = now.add(const Duration(minutes: 1));
    final due = [
      for (final r in plan)
        if (r.at.isAfter(soon)) r,
    ];
    final planned = [for (final r in due) _describe(r)].join('\n');
    if (planned == _planned) return;

    final today = ReleaseReminder(
      day: DateTime(now.year, now.month, now.day),
      volumes: const [],
    );
    final keep = {
      for (final r in due) r.id,
      // Android may still be about to show it, up to an hour late.
      if (!today.at.isAfter(soon)) today.id,
    };
    for (final id in await _notifications.pending()) {
      if (!keep.contains(id)) await _notifications.cancel(id);
    }
    if (due.isNotEmpty) await _settings.setReleaseRemindersPlanned(true);
    for (final reminder in due) {
      await _notifications.schedule(reminder);
    }
    _planned = planned;
  }

  Future<void> _clear() async {
    if (_planned == _cleared) return;
    await _start();
    await _notifications.cancelAll();
    await _settings.setReleaseRemindersPlanned(false);
    _planned = _cleared;
  }

  static String _describe(ReleaseReminder reminder) {
    final text = ReminderText.of(reminder);
    return [
      reminder.at.millisecondsSinceEpoch,
      text.title,
      text.body,
    ].join('|');
  }

  Future<List<ReleaseReminder>> _plan(
    List<SeriesWork> works, {
    required DateTime from,
  }) async => ReminderPlanner.plan(
    works: works,
    library: await _library.load(),
    rules: _rules,
    from: from,
  );
}
