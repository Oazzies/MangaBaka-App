import 'dart:async';

import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/theme_controller.dart';
import 'package:mangabaka_app/features/home_widget/models/widget_tap.dart';
import 'package:mangabaka_app/features/home_widget/services/home_widget_channel.dart';
import 'package:mangabaka_app/features/home_widget/services/widget_covers.dart';
import 'package:mangabaka_app/features/home_widget/services/widget_library.dart';
import 'package:mangabaka_app/features/home_widget/services/widget_snapshots.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

/// Keeps the home screen widget in step with the app, and saves and sends what was tapped on it.
/// While the app is closed Android starts a second engine for that, which ends after one [sync].
class HomeWidgetService {
  HomeWidgetService({
    required LibraryService library,
    required ProfileAuthService auth,
    WidgetCovers? covers,
    HomeWidgetChannel channel = const HomeWidgetChannel(),
  }) : _library = library,
       _auth = auth,
       _channel = channel,
       _covers = covers ?? WidgetCovers();

  final LibraryService _library;
  final ProfileAuthService _auth;
  final HomeWidgetChannel _channel;
  final WidgetCovers _covers;

  late final _entries = WidgetLibrary(_library.database);
  late final _snapshots = WidgetSnapshots(
    library: _entries,
    covers: _covers,
    auth: _auth,
  );

  static final _logger = LoggingService.logger;

  /// A library sync writes page after page.
  static const Duration settleTime = Duration(seconds: 1);

  bool _isPlaced = false;

  /// The first [sync] can overtake the answer that says whether there is a widget.
  Future<void> _started = Future.value();
  Timer? _timer;
  StreamSubscription<void>? _changes;
  late final _sources = [
    SettingsManager(),
    ThemeController(),
    LocalizationService(),
    _auth,
  ];

  /// Never throws: the app works without a widget.
  Future<void> start({
    required void Function(WidgetTarget target) onOpen,
  }) async {
    if (!_channel.isSupported) return;
    _channel.listen(onSync: sync, onPlaced: _setPlaced, onOpen: onOpen);
    for (final source in _sources) {
      source.addListener(_changed);
    }
    _changes = _entries.changes.listen((_) => _changed());
    try {
      final (:isPlaced, :target) = await _channel.ready();
      if (target != null) onOpen(target);
      _setPlaced(isPlaced);
    } catch (e, st) {
      _logger.severe('The home screen widget could not start', e, st);
    }
  }

  /// For the engine without the app: Android asks for one [sync], and takes the engine down.
  Future<void> startInBackground() {
    _channel.listen(onSync: sync, onStop: _stop);
    return _started = _channel.ready().then((start) {
      _isPlaced = start.isPlaced;
    });
  }

  /// The app is opening and waits for this. A change on its way is safe: it is stored, and the app
  /// picks it up like any other that got no answer.
  Future<void> _stop() async {
    await _auth.retire();
    await _library.database.close();
    await LoggingService.flush();
  }

  void dispose() {
    _timer?.cancel();
    unawaited(_changes?.cancel());
    for (final source in _sources) {
      source.removeListener(_changed);
    }
  }

  void _setPlaced(bool isPlaced) {
    _isPlaced = isPlaced;
    _changed();
  }

  void _changed() {
    _timer?.cancel();
    if (!_isPlaced) return;
    _timer = Timer(settleTime, () => unawaited(_publishQuietly()));
  }

  Future<void> _publishQuietly() async {
    try {
      await publish();
    } catch (e, st) {
      _logger.warning('The home screen widget was not updated', e, st);
    }
  }

  /// Throws when a tap could not be saved, and Android keeps them all: each names the number to
  /// end up at, so saving it twice does no harm.
  Future<void> sync(List<WidgetTap> taps) async {
    // At once: each is stored before its request, and one that hangs must not hold back the others.
    await Future.wait(taps.map(_save));
    await _started;
    if (_isPlaced) await publish();
  }

  Future<void> _save(WidgetTap tap) async {
    try {
      if (tap.account == null || tap.account != await _auth.libraryOwnerId()) {
        _logger.warning('A tap on the widget was for another account');
        return;
      }
      await _library.raiseLibraryEntryProgress(
        tap.seriesId,
        chapter: tap.isVolume ? null : tap.value,
        volume: tap.isVolume ? tap.value : null,
      );
    } on SessionExpiredException catch (e) {
      _logger.warning('A tap on the widget came after the sign-out: $e');
    }
  }

  Future<void> _lastPublish = Future.value();

  /// One after the other, so that an older one never lands on top.
  Future<void> publish() {
    final run = _lastPublish.then((_) => _publish());
    _lastPublish = run.then((_) {}, onError: (Object _) {});
    return run;
  }

  Future<void> _publish() async {
    final snapshot = await _snapshots.read();
    await _channel.publish(snapshot);
    final missing = [
      for (final row in snapshot.rows)
        if (row.coverPath == null) row.coverUrl,
    ];
    if (missing.isNotEmpty && await _covers.fetch(missing)) {
      await _channel.publish(await _snapshots.read());
    }
    await _covers.keepOnly(snapshot.rows.map((row) => row.coverUrl));
  }
}
