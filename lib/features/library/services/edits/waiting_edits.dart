import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/features/library/models/entry_edit.dart';
import 'package:mangabaka_app/features/library/models/waiting_edit.dart';
import 'package:mangabaka_app/features/library/services/edits/edit_sender.dart';
import 'package:mangabaka_app/features/library/services/mappers/db_to_api_mapper.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

/// The changes that could not be sent yet: what the screens show of them, and when they go out.
/// That is while the app is open: on a start, on coming back to it, and once the server answers.
class WaitingEdits {
  WaitingEdits({
    required AppDatabase database,
    required EditSender sender,
    required ProfileAuthService auth,
    required Future<void> Function() sync,
    BackendHealthService? health,
    this.retryDelays = const [
      Duration(seconds: 15),
      Duration(seconds: 30),
      Duration(minutes: 1),
      Duration(minutes: 2),
      Duration(minutes: 5),
    ],
  }) : _database = database,
       _sender = sender,
       _auth = auth,
       _sync = sync,
       _health = health;

  final AppDatabase _database;
  final EditSender _sender;
  final ProfileAuthService _auth;

  /// A library sync, which sends what waits once it knows what changed on the website.
  final Future<void> Function() _sync;
  final BackendHealthService? _health;
  final List<Duration> retryDelays;

  static final _logger = LoggingService.logger;

  final ValueNotifier<List<WaitingEdit>> _list = ValueNotifier(const []);
  ValueListenable<List<WaitingEdit>> get list => _list;

  final ValueNotifier<int> _unsent = ValueNotifier(0);

  /// The changes in [list], those on their way right now, and those set back after an attempt: what
  /// was sent then may have arrived.
  ValueListenable<int> get unsent => _unsent;

  final StreamController<EditNotice> _notices = StreamController.broadcast();
  Stream<EditNotice> get notices => _notices.stream;

  UnsentEditsDao get _dao => _database.unsentEditsDao;

  StreamSubscription<List<UnsentEditRow>>? _rows;
  AppLifecycleListener? _lifecycle;
  Timer? _timer;
  int _retry = 0;
  bool _isHidden = false;
  bool _wasSignedIn = false;
  bool _isLoaded = false;

  /// Never throws: without it a change is still sent when it is made.
  Future<void> start() async {
    try {
      await _dao.markAllWaiting();
    } catch (e, st) {
      _logger.severe('Could not pick up the unsent edits', e, st);
    }
    _sender
      ..onWaits = _onWaits
      ..onRefused = _onRefused;
    _wasSignedIn = _auth.isLoggedIn;
    _auth.addListener(_onAuthChanged);
    _health?.status.addListener(_onHealthChanged);
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _isHidden = true;
        _timer?.cancel();
      },
      onShow: () {
        _isHidden = false;
        _sendSoon();
      },
    );
    _rows = _dao.watchUnsent().listen(
      _onRows,
      onError: (Object e, StackTrace st) =>
          _logger.severe('Error watching the waiting edits', e, st),
    );
  }

  void dispose() {
    _timer?.cancel();
    _rows?.cancel();
    _lifecycle?.dispose();
    _auth.removeListener(_onAuthChanged);
    _health?.status.removeListener(_onHealthChanged);
    _notices.close();
    _list.dispose();
    _unsent.dispose();
  }

  List<UnsentEditRow> _seen = const [];

  void _onRows(List<UnsentEditRow> rows) {
    _seen = rows;
    final bySeries = <String, WaitingEdit>{};
    var unsent = 0;
    for (final row in rows) {
      final isSetBack = row.edit.value == row.edit.base;
      if (!isSetBack || !row.edit.isWaiting || row.edit.sent != null) unsent++;
      if (isSetBack || !row.edit.isWaiting) continue;
      final field = EntryEdit.named(row.edit.field);
      if (field == null) continue;
      if (_sender.unsent.checking.contains((row.edit.seriesId, field))) continue;
      bySeries
          .putIfAbsent(
            row.edit.seriesId,
            () => WaitingEdit(
              series: DbToApiMapper.seriesFromDb(row.series),
              values: {},
            ),
          )
          .values[field] = jsonDecode(
        row.edit.value,
      );
    }
    final isFirst = _isLoaded && _list.value.isEmpty && bySeries.isNotEmpty;
    _list.value = bySeries.values.toList();
    _unsent.value = unsent;
    if (isFirst) {
      _notices.add(EditSavedOnDevice(isSignedIn: _auth.isLoggedIn));
    }
    // The start of the app syncs by itself; this is for when that fails.
    if (!_isLoaded && unsent > 0) _schedule();
    _isLoaded = true;
  }

  void _onWaits({required bool wasTried}) {
    if (_isLoaded) _onRows(_seen);
    _retry = 0;
    wasTried ? _schedule() : _sendSoon();
  }

  Future<void> _onRefused(List<String> seriesIds) async {
    final series = await (_database.select(
      _database.seriesTable,
    )..where((t) => t.id.isIn(seriesIds))).get();
    if (series.isEmpty || _notices.isClosed) return;
    _notices.add(EditRefused(series.map(DbToApiMapper.seriesFromDb).toList()));
  }

  void _onAuthChanged() {
    final isSignedIn = _auth.isLoggedIn;
    if (isSignedIn == _wasSignedIn) return;
    _wasSignedIn = isSignedIn;
    isSignedIn ? _sendSoon() : _timer?.cancel();
  }

  void _onHealthChanged() {
    if (_health?.status.value == BackendHealthStatus.healthy) _sendSoon();
  }

  void _sendSoon() {
    _retry = 0;
    // While the server is known to be down its own checks tell when it is back.
    if (!(_health?.isDown ?? false)) unawaited(sendNow());
  }

  Future<void>? _attempt;

  /// Completes when what waited is sent or could not be; never throws.
  Future<void> sendNow() =>
      _attempt ??= _send().whenComplete(() => _attempt = null);

  /// As [sendNow], and also takes what is on its way or came too late for an attempt under way.
  Future<void> sendAll() async {
    await _sender.idle;
    final isJoined = _attempt != null;
    await sendNow();
    if (isJoined) await sendNow();
  }

  Future<void> _send() async {
    _timer?.cancel();
    try {
      if (!_auth.isLoggedIn || !await _hasWaiting()) return;
      // Asked first, so that being offline does not show as a failed library sync.
      if (await _health?.checkNow() ?? true) await _sync();
      if (await _hasWaiting()) _schedule();
    } catch (e) {
      _logger.warning('The waiting edits could not be sent: $e');
      _schedule();
    }
  }

  Future<bool> _hasWaiting() async =>
      (await _dao.all()).any((edit) => edit.isWaiting);

  void _schedule() {
    _timer?.cancel();
    if (_isHidden || !_auth.isLoggedIn || (_health?.isDown ?? false)) return;
    final delay = retryDelays[_retry.clamp(0, retryDelays.length - 1)];
    _retry++;
    _timer = Timer(delay, () => unawaited(sendNow()));
  }
}
