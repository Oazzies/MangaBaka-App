import 'dart:async';
import 'dart:collection';

import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// Each publisher's best known series, kept for the session. The publisher list carries none, and
/// they take a request each, so a card asks for its own once it is about to be seen.
class PublisherCovers {
  static final _logger = LoggingService.logger;

  final Future<List<Series>> Function(String publisherId) _fetch;

  PublisherCovers(this._fetch);

  static const int perPublisher = 4;
  static const int _atOnce = 3;

  final Map<String, List<Series>> _known = {};
  final Map<String, Future<List<Series>>> _pending = {};
  final Queue<Completer<void>> _waiting = Queue();
  int _running = 0;

  /// What may be shown differs per content preference, so each has its own answer.
  static String _key(String id) =>
      '$id|${SettingsManager().contentPreferences.join(',')}';

  List<Series>? peek(String publisherId) => _known[_key(publisherId)];

  /// Never throws: without covers a card still says who the publisher is.
  Future<List<Series>> load(String publisherId) {
    final key = _key(publisherId);
    final known = _known[key];
    if (known != null) return Future.value(known);
    return _pending[key] ??= _load(publisherId, key);
  }

  Future<List<Series>> _load(String publisherId, String key) async {
    if (_running >= _atOnce) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    _running++;
    try {
      return _known[key] = await _fetch(publisherId);
    } catch (e) {
      _logger.warning('Covers of publisher $publisherId failed: $e');
      return const [];
    } finally {
      _running--;
      unawaited(_pending.remove(key));
      if (_waiting.isNotEmpty) _waiting.removeFirst().complete();
    }
  }
}
