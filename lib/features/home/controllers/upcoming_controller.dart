import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/home/models/upcoming_filter.dart';
import 'package:mangabaka_app/features/home/services/upcoming_service.dart';

/// The release calendar: whole days up to a horizon that moves [spanDays] at a time, searched and
/// filtered on the device, because `/works/upcoming` takes no search or filter params.
class UpcomingController extends ChangeNotifier {
  static final _logger = LoggingService.logger;

  static const int spanDays = 30;

  final UpcomingService _service;
  final void Function(UpcomingData data)? _onLoaded;
  final LatestRequest _request = LatestRequest();

  /// What Home already loaded: shown only once the days up to the horizon are complete.
  UpcomingData _known;

  /// [onLoaded] gets every complete answer, so the next visit starts from it.
  UpcomingController({
    required UpcomingService service,
    UpcomingData? initial,
    void Function(UpcomingData data)? onLoaded,
  }) : _service = service,
       _onLoaded = onLoaded,
       _known = initial ?? UpcomingData.empty;

  UpcomingData _data = UpcomingData.empty;
  UpcomingData get data => _data;

  int _span = spanDays;
  DateTime get _horizon => _service.dayAfter(_span);

  bool _loading = false;
  bool get loading => _loading;
  bool get firstLoad => _loading && _data.works.isEmpty;

  /// Set only when there is nothing on screen; a failed later page sets [loadMoreFailed].
  String? _errorKey;
  String? get errorKey => _errorKey;

  bool _loadMoreFailed = false;
  bool get loadMoreFailed => _loadMoreFailed;

  bool _onlyLibrary = false;
  bool get onlyLibrary => _onlyLibrary;

  String _query = '';
  String get query => _query;

  UpcomingFilter _filter = const UpcomingFilter();
  UpcomingFilter get filter => _filter;

  bool get hasLater => _data.hasMore || _dayAfterHorizon(_data) != null;

  DateTime? _dayAfterHorizon(UpcomingData data) {
    DateTime? next;
    for (final w in data.works) {
      final day = UpcomingData.dayOf(w);
      if (day == null || !day.isAfter(_horizon)) continue;
      if (next == null || day.isBefore(next)) next = day;
    }
    return next;
  }

  bool _disposed = false;
  List<UpcomingDay>? _days;
  UpcomingFilterOptions? _options;

  List<UpcomingDay> get days => _days ??= _data.byDay(_shown());

  /// Counted over every loaded day, so picking one value never empties the others.
  UpcomingFilterOptions get options =>
      _options ??= UpcomingFilterOptions.of(_inRange(), _data);

  Iterable<UpcomingRelease> _inRange() => _data.releases.where((r) {
    final day = UpcomingData.dayOf(r.work);
    return day == null || !day.isAfter(_horizon);
  });

  Iterable<UpcomingRelease> _shown() => _inRange().where(
    (r) =>
        (!_onlyLibrary || _data.isInLibrary(r.work)) &&
        _filter.matches(r, _data) &&
        UpcomingFilter.matchesQuery(r, _data, _query),
  );

  /// Shows what is known when it is complete, and else waits for the rest, so days never trickle in.
  Future<void> start() async {
    final known = _known;
    if (known.works.isEmpty ||
        !known.reaches(_horizon) ||
        _service.isStale(known)) {
      return _load(from: known);
    }
    _show(known);
    final ticket = _request.begin();
    final marked = await _service.withLibrary(known);
    if (_isCurrent(ticket)) _show(marked);
  }

  Future<void> refresh() => _load(from: UpcomingData.empty);

  Future<void> retry() => _retry();
  late Future<void> Function() _retry = start;

  Future<void> showLater() =>
      _loading ? Future.value() : _load(from: _data, later: true);

  void setOnlyLibrary(bool value) {
    if (value == _onlyLibrary) return;
    _onlyLibrary = value;
    _changed();
  }

  void setQuery(String value) {
    if (value == _query) return;
    _query = value;
    _changed();
  }

  void setFilter(UpcomingFilter value) {
    _filter = value;
    _changed();
  }

  void clearSearch() {
    _query = '';
    _filter = const UpcomingFilter();
    _changed();
  }

  /// The list changes once, when everything asked for is in; a failure keeps what was there.
  Future<void> _load({required UpcomingData from, bool later = false}) async {
    final ticket = _request.begin();
    _loading = true;
    _loadMoreFailed = false;
    _errorKey = null;
    _notify();
    try {
      var span = later ? _span + spanDays : _span;
      var data = await _service.through(from, span);
      while (later && _isGap(data, span)) {
        if (!_isCurrent(ticket)) return;
        span += spanDays;
        data = await _service.through(data, span);
      }
      if (!_isCurrent(ticket)) return;
      _span = span;
      _known = data;
      _show(data);
      _onLoaded?.call(data);
    } catch (e, st) {
      if (!_isCurrent(ticket)) return;
      _logger.warning('Upcoming releases failed', e, st);
      _retry = later
          ? showLater
          : _data.works.isEmpty
          ? start
          : refresh;
      if (_data.works.isEmpty) _show(_known);
      if (_data.works.isEmpty) {
        _errorKey = ErrorMessages.keyFor(e);
      } else {
        _loadMoreFailed = true;
      }
    }
    _loading = false;
    _notify();
  }

  /// Nothing new within [span], though there may be further on: worth another look, not a button
  /// that seems to do nothing.
  bool _isGap(UpcomingData data, int span) {
    if (span >= UpcomingService.maxDays) return false;
    final next = _dayAfterHorizon(data);
    return next?.isAfter(_service.dayAfter(span)) ?? data.hasMore;
  }

  void _show(UpcomingData data) {
    _data = data;
    _changed();
  }

  void _changed() {
    _days = null;
    _options = null;
    _notify();
  }

  bool _isCurrent(int ticket) => !_disposed && _request.isCurrent(ticket);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _request.invalidate();
    super.dispose();
  }
}
