import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/stacks/models/stack_status.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';

enum StackReaction { vote, save, follow }

/// Same-frame [request]s go out as one batched `GET /v2/my/stacks/status`.
class StackStatusController extends ChangeNotifier {
  static final _logger = LoggingService.logger;

  final StackService? _serviceOverride;
  final ProfileAuthService? _authOverride;

  StackStatusController({StackService? service, ProfileAuthService? auth})
    : _serviceOverride = service,
      _authOverride = auth {
    _authRef = _auth..addListener(_onAuthChanged);
    _wasLoggedIn = _authRef.isLoggedIn;
  }

  StackService get _service => _serviceOverride ?? getIt<StackService>();
  ProfileAuthService get _auth => _authOverride ?? getIt<ProfileAuthService>();

  late final ProfileAuthService _authRef;
  final Map<int, StackStatus> _status = {};
  final Set<int> _queued = {};
  final Set<int> _inFlight = {};
  final Set<int> _busy = {};
  bool _flushScheduled = false;
  bool _wasLoggedIn = false;
  // A response that lands after a sign-out or account switch belongs to the previous user.
  final LatestRequest _session = LatestRequest();
  late int _sessionTicket = _session.begin();

  bool get available => _auth.hasStackScopes;

  StackStatus? of(int id) => _status[id];

  bool isBusy(int id) => _busy.contains(id);

  void request(Iterable<int> ids) {
    if (!available) return;
    var added = false;
    for (final id in ids) {
      if (_status.containsKey(id) || _inFlight.contains(id)) continue;
      added = _queued.add(id) || added;
    }
    if (!added || _flushScheduled) return;
    _flushScheduled = true;
    scheduleMicrotask(_flush);
  }

  Future<void> refresh(Iterable<int> ids) async {
    if (!available) return;
    final list = ids.toList();
    if (list.isEmpty) return;
    final ticket = _sessionTicket;
    try {
      final loaded = await _service.status(list);
      if (!_session.isCurrent(ticket)) return;
      _status.addAll(loaded);
      notifyListeners();
    } catch (e) {
      _logger.fine('Stack status refresh failed: $e');
    }
  }

  Future<void> _flush() async {
    _flushScheduled = false;
    final ids = _queued.toList();
    _queued.clear();
    if (ids.isEmpty) return;
    _inFlight.addAll(ids);
    final ticket = _sessionTicket;
    try {
      final loaded = await _service.status(ids);
      if (!_session.isCurrent(ticket)) return;
      _status.addAll(loaded);
      notifyListeners();
    } catch (e) {
      // A missing status just leaves the buttons on the listing's counts.
      _logger.fine('Stack status load failed: $e');
    } finally {
      _inFlight.removeAll(ids);
    }
  }

  Future<void> toggle(
    int id,
    StackReaction reaction, {
    StackStatus? fallback,
  }) async {
    if (_busy.contains(id)) return;
    final before = _status[id] ?? fallback ?? StackStatus(id: id);
    final after = switch (reaction) {
      StackReaction.vote => before.toggledVote(),
      StackReaction.save => before.toggledSave(),
      StackReaction.follow => before.toggledFollow(),
    };
    _status[id] = after;
    _busy.add(id);
    notifyListeners();

    final ticket = _sessionTicket;
    try {
      final result = await switch (reaction) {
        StackReaction.vote =>
          before.hasVoted ? _service.unvote(id) : _service.vote(id),
        StackReaction.save =>
          before.hasSaved ? _service.unsave(id) : _service.save(id),
        StackReaction.follow =>
          before.hasFollowed ? _service.unfollow(id) : _service.follow(id),
      };
      if (!_session.isCurrent(ticket)) return;
      if (result.id == id) _status[id] = result;
      if (reaction != StackReaction.vote) markListsChanged();
    } catch (e) {
      if (_session.isCurrent(ticket)) _status[id] = before;
      rethrow;
    } finally {
      _busy.remove(id);
      notifyListeners();
    }
  }

  final ValueNotifier<int> listsRevision = ValueNotifier(0);

  void markListsChanged() => listsRevision.value++;

  void _onAuthChanged() {
    final loggedIn = _authRef.isLoggedIn;
    if (loggedIn != _wasLoggedIn) clear();
    _wasLoggedIn = loggedIn;
  }

  void clear() {
    _sessionTicket = _session.begin();
    _queued.clear();
    _busy.clear();
    if (_status.isEmpty) return;
    _status.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _authRef.removeListener(_onAuthChanged);
    listsRevision.dispose();
    super.dispose();
  }
}
