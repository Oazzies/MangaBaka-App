import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/services/library_series_client.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/library_export.dart';
import 'package:mangabaka_app/features/transfer/services/library_exporter.dart';

/// Exports what the account holds rather than the copy on this device, which lacks some fields.
class ExportController extends ChangeNotifier {
  ExportController({
    required Future<AccountSnapshot> Function() readAccount,
    required Future<Map<int, Series>> Function() knownSeries,
    required Future<SeriesLookup> Function(List<String> ids) fetchSeries,
    DateTime Function()? now,
  }) : _readAccount = readAccount,
       _knownSeries = knownSeries,
       _fetchSeries = fetchSeries,
       _now = now ?? DateTime.now;

  static const int _batch = 50;
  static final _logger = LoggingService.logger;

  final Future<AccountSnapshot> Function() _readAccount;
  final Future<Map<int, Series>> Function() _knownSeries;
  final Future<SeriesLookup> Function(List<String> ids) _fetchSeries;
  final DateTime Function() _now;

  AccountSnapshot? _account;
  Map<int, Series> _series = const {};
  final Set<String> _states = {...EntryValues.states};
  ExportFormat _format = ExportFormat.mangaBaka;
  LibraryExport? _result;
  Map<String, int> _counts = const {};
  bool _isLoading = false;
  String? _errorKey;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  bool get isLoaded => _account != null;
  String? get errorKey => _errorKey;

  ExportFormat get format => _format;
  set format(ExportFormat value) {
    _format = value;
    _changed();
  }

  bool includes(String state) => _states.contains(state);

  void toggle(String state) {
    if (!_states.remove(state)) _states.add(state);
    _changed();
  }

  int count(String state) => _counts[state] ?? 0;

  /// Null until the library is loaded.
  LibraryExport? get result {
    final account = _account;
    if (account == null) return null;
    return _result ??= LibraryExporter.build(
      _format,
      account,
      series: _series,
      at: _now(),
      where: (e) => _states.contains(e.values.state),
    );
  }

  String get fileName => LibraryExporter.fileName(_format, _now());

  Future<void> load() async {
    if (_isLoading) return;
    _isLoading = true;
    _errorKey = null;
    _notify();
    try {
      final account = await _readAccount();
      final series = {...await _knownSeries()};
      await _complete(series, account);
      final counts = <String, int>{};
      for (final entry in account.entries.values) {
        counts.update(entry.values.state!, (n) => n + 1, ifAbsent: () => 1);
      }
      _account = account;
      _series = series;
      _counts = counts;
      _result = null;
    } catch (e, st) {
      _logger.warning('The library could not be read for an export', e, st);
      _errorKey = ErrorMessages.keyFor(e);
    }
    _isLoading = false;
    _notify();
  }

  /// A title that can't be fetched fails the load: leaving the series out would go unnoticed.
  Future<void> _complete(
    Map<int, Series> series,
    AccountSnapshot account,
  ) async {
    final missing = [
      for (final id in account.entries.keys)
        if (!series.containsKey(id)) '$id',
    ];
    for (var i = 0; i < missing.length; i += _batch) {
      final ids = missing.sublist(i, min(i + _batch, missing.length));
      final answer = await _fetchSeries(ids);
      if (answer.failed.isNotEmpty) throw StateError('series lookup failed');
      for (final s in answer.series) {
        if (int.tryParse(s.id) case final id?) series[id] = s;
      }
    }
  }

  void _changed() {
    _result = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
