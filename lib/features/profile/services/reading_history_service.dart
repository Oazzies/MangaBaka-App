import 'dart:async';

import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/models/activity_query.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

/// The signed-in user's reading sessions back to a date, kept in memory so a second read only
/// fetches the newest ones.
class ReadingHistoryService {
  // Adding a series is its own event type, so progress that came with an import stays out.
  static const ActivityQuery _query = ActivityQuery(
    window: ActivityWindow.threeHours,
    eventTypes: [
      ActivityEventType.progressUpdate,
      ActivityEventType.stateChange,
    ],
  );

  /// A session card in the three-hour window can keep growing for this long.
  static const Duration _openFor = Duration(days: 2);

  /// The API allows 180 requests a minute, the first five at once.
  static const int _burst = 4;
  static const Duration _pace = Duration(milliseconds: 350);

  final ActivityService _activity;
  final ProfileAuthService _auth;
  final Future<void> Function(Duration) _delay;

  List<ActivitySeriesCard> _cards = const [];
  DateTime? _heldFrom;
  String? _account;
  int _generation = 0;
  Future<void> _last = Future.value();

  ReadingHistoryService({
    required ActivityService activity,
    required ProfileAuthService auth,
    Future<void> Function(Duration)? delay,
  }) : _activity = activity,
       _auth = auth,
       _delay = delay ?? Future<void>.delayed {
    _auth.addListener(_onAuthChanged);
  }

  /// Newest first. Calls run one after another, so the second finds what the first read.
  Future<List<ActivitySeriesCard>> since(DateTime from) {
    final read = _last.then((_) => _since(from));
    _last = read.then((_) {}, onError: (_) {});
    return read;
  }

  Future<List<ActivitySeriesCard>> _since(DateTime from) async {
    final account = _auth.cachedProfile?.id;
    if (account == null || account != _account) _forget();
    _account = account;
    final generation = _generation;

    final heldFrom = _heldFrom;
    final newest = _cards.isEmpty ? null : _endOf(_cards.first);
    if (heldFrom == null || newest == null || from.isBefore(heldFrom)) {
      final cards = await _readBackTo(from, generation);
      _cards = cards;
      _heldFrom = from;
    } else {
      final changedFrom = newest.subtract(_openFor);
      final fresh = await _readBackTo(changedFrom, generation);
      _cards = [
        ...fresh,
        for (final card in _cards)
          if (_endOf(card)!.isBefore(changedFrom)) card,
      ];
    }
    return [
      for (final card in _cards)
        if (!_endOf(card)!.isBefore(from)) card,
    ];
  }

  Future<List<ActivitySeriesCard>> _readBackTo(
    DateTime from,
    int generation,
  ) async {
    final cards = <ActivitySeriesCard>[];
    final seen = <String>{};
    String? cursor;
    for (var pages = 0; ; pages++) {
      if (pages >= _burst) await _delay(_pace);
      final page = await _activity.mine(query: _query, cursor: cursor);
      if (generation != _generation) throw SessionExpiredException();
      for (final card in page.cards) {
        final end = _endOf(card);
        if (end == null) continue;
        if (end.isBefore(from)) return cards;
        if (card is ActivitySeriesCard && seen.add(card.id)) cards.add(card);
      }
      if (!page.hasMore || page.cursor == cursor) return cards;
      cursor = page.cursor;
    }
  }

  static DateTime? _endOf(ActivityCard card) => card.endedAt ?? card.startedAt;

  void _onAuthChanged() {
    if (_account != null && _auth.cachedProfile?.id != _account) _forget();
  }

  void _forget() {
    _generation++;
    _cards = const [];
    _heldFrom = null;
    _account = null;
  }

  void dispose() {
    _auth.removeListener(_onAuthChanged);
    _forget();
  }
}
