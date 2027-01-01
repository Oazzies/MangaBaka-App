part of 'settings_manager.dart';

extension ReviewSettings on SettingsManager {
  /// Library series that were removed from MangaBaka and that the user decided to keep.
  List<String> get keptRemovedSeries => _s.keptRemovedSeries.value;
  Future<void> keepRemovedSeries(String seriesId) {
    final kept = keptRemovedSeries;
    if (kept.contains(seriesId)) return Future.value();
    return _apply(_s.keptRemovedSeries, [...kept, seriesId]);
  }
}
