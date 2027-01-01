import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/series_review/models/review_item.dart';
import 'package:mangabaka_app/features/series_review/models/review_outcome.dart';
import 'package:mangabaka_app/features/series_review/services/series_review_loader.dart';
import 'package:mangabaka_app/features/series_review/services/series_review_writer.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';

class SeriesReviewController extends ChangeNotifier {
  SeriesReviewController({
    required SeriesReviewLoader loader,
    required SeriesReviewWriter writer,
    Future<void> Function()? afterWrite,
  }) : _loader = loader,
       _writer = writer,
       _afterWrite = afterWrite;

  static final _logger = LoggingService.logger;

  final SeriesReviewLoader _loader;
  final SeriesReviewWriter _writer;
  final Future<void> Function()? _afterWrite;

  List<ReviewItem> _items = const [];
  int _unresolved = 0;
  Set<ReviewItem> _working = const {};
  bool _isLoading = false;
  String? _errorKey;
  bool _disposed = false;

  List<ReviewItem> get items => _items;

  /// How many could not be looked up.
  int get unresolved => _unresolved;
  bool get isLoading => _isLoading;

  /// Why the review could not be loaded.
  String? get errorKey => _errorKey;

  /// Whether something is being written, which nothing may interrupt.
  bool get isBusy => _working.isNotEmpty;

  /// Whether the user can settle something now.
  bool get isIdle => !isBusy && !_isLoading;
  bool isWorkingOn(ReviewItem item) => _working.contains(item);

  List<ReviewItem> of(ReviewKind kind) => [
    for (final item in _items)
      if (item.kind == kind) item,
  ];

  /// What can move in one go. Of series merged into the same one only the first: after it, the
  /// others have an entry to be combined with.
  List<ReviewItem> get movable {
    final taken = <int?>{};
    return [
      for (final item in of(ReviewKind.move))
        if (taken.add(item.targetId)) item,
    ];
  }

  Future<void> load() async {
    if (_isLoading || isBusy) return;
    _isLoading = true;
    _errorKey = null;
    _notify();
    try {
      final review = await _loader.load(_items);
      _items = review.items;
      _unresolved = review.unresolved;
    } catch (e, st) {
      _logger.warning('Merged and removed series could not be loaded', e, st);
      _errorKey = ErrorMessages.keyFor(e);
    }
    _isLoading = false;
    _notify();
  }

  void choose(ReviewItem item, EntryField field, ReviewSide side) {
    if (isBusy) return;
    item.choose(field, side);
    _notify();
  }

  void chooseAll(ReviewItem item, ReviewSide side) {
    if (isBusy) return;
    item.chooseAll(side);
    _notify();
  }

  /// Changes nothing on the account.
  Future<void> keep(ReviewItem item) async {
    if (!isIdle || item.kind != ReviewKind.removed) return;
    _loader.forget(item);
    _items = [
      for (final other in _items)
        if (other != item) other,
    ];
    _notify();
    await SettingsManager().keepRemovedSeries(item.series.id);
  }

  /// Moves, combines or removes [items], each by its kind. Null while it is busy or loading.
  Future<(ReviewOutcome, String? errorKey)?> settle(
    List<ReviewItem> items,
  ) async {
    if (!isIdle || items.isEmpty) return null;
    _working = {...items};
    for (final other in _items) {
      // Its new entry is about to hold more than it was tried with.
      if (!_working.contains(other) &&
          items.any((i) => i.targetId == other.targetId)) {
        other.wasSent = false;
      }
    }
    _notify();
    ReviewOutcome outcome;
    try {
      outcome = await _writer.settle(items);
      if (outcome.account case final account?) {
        _items = _loader.sort(account, _items);
        _errorKey = null;
      }
    } catch (e, st) {
      _logger.severe('A review could not be carried out', e, st);
      outcome = ReviewOutcome(failed: items.length, error: e);
    }
    _working = const {};
    _notify();
    unawaited(_refresh());
    return (
      outcome,
      switch (outcome.error) {
        null => null,
        final TransferException e => e.key,
        final e => ErrorMessages.keyFor(e),
      },
    );
  }

  Future<void> _refresh() async {
    try {
      await _afterWrite?.call();
    } catch (e, st) {
      // The library's own banner reports a failed sync.
      _logger.warning('The library did not refresh after a review', e, st);
    }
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
