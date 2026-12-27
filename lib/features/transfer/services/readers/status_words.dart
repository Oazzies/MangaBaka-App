/// The reading statuses other trackers and people's own spreadsheets use.
abstract final class StatusWords {
  static const _words = {
    'reading': {
      'reading',
      'current',
      'currentlyreading',
      'inprogress',
      'ongoing',
    },
    'completed': {'completed', 'complete', 'finished', 'read', 'done'},
    'paused': {'onhold', 'paused', 'hold'},
    'dropped': {'dropped', 'abandoned'},
    'plan_to_read': {
      'plantoread',
      'planned',
      'planning',
      'ptr',
      'wanttoread',
      'toread',
    },
    'rereading': {'rereading', 'repeating'},
    'considering': {'considering', 'maybe'},
  };

  static final Map<String, String> _states = {
    for (final MapEntry(key: state, value: words) in _words.entries)
      for (final word in words) word: state,
  };

  /// Null for a word that names no status: the entry then takes the status the user picks.
  static String? stateOf(Object? raw) => raw == null
      ? null
      : _states['$raw'.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '')];
}
