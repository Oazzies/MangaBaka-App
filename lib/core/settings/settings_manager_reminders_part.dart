part of 'settings_manager.dart';

extension ReminderSettings on SettingsManager {
  bool get releaseReminders => _s.releaseReminders.value;
  Future<void> setReleaseReminders(bool value) =>
      _apply(_s.releaseReminders, value);

  /// Whether the system may still hold reminders, which outlive the app that planned them.
  bool get releaseRemindersPlanned => _s.releaseRemindersPlanned.value;
  Future<void> setReleaseRemindersPlanned(bool value) =>
      _apply(_s.releaseRemindersPlanned, value);

  /// Series whose switch was set by hand, against what their library state says.
  Set<String> get releaseReminderSeriesOn =>
      _s.releaseReminderSeriesOn.value.toSet();
  Set<String> get releaseReminderSeriesOff =>
      _s.releaseReminderSeriesOff.value.toSet();

  /// Null lets the library state decide again.
  Future<void> setReleaseReminderFor(String seriesId, bool? value) async {
    await _apply(_s.releaseReminderSeriesOn, [
      ...releaseReminderSeriesOn.where((id) => id != seriesId),
      if (value == true) seriesId,
    ]);
    await _apply(_s.releaseReminderSeriesOff, [
      ...releaseReminderSeriesOff.where((id) => id != seriesId),
      if (value == false) seriesId,
    ]);
  }
}
