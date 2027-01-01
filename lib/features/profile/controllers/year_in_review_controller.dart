import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/profile/models/year_in_review.dart';
import 'package:mangabaka_app/features/profile/services/year_in_review_service.dart';

/// One year at a time; the one on screen stays until the next has loaded.
class YearInReviewController extends ChangeNotifier {
  final YearInReviewService _service;
  final LatestRequest _request = LatestRequest();

  int _year;
  YearInReview? _review;
  Object? _error;
  bool _loading = false;
  bool _disposed = false;

  YearInReviewController(this._service, this._year);

  List<int> get years => _service.years;
  int get year => _year;

  /// Null while the first year loads, and when [year] failed to.
  YearInReview? get review => _review;
  Object? get error => _error;
  bool get loading => _loading;

  void select(int year) {
    if (year == _year) return;
    _year = year;
    load();
  }

  Future<void> load() async {
    final ticket = _request.begin();
    _error = null;
    _loading = true;
    _notify();
    try {
      final review = await _service.load(_year);
      if (!_request.isCurrent(ticket)) return;
      _review = review;
    } catch (e, st) {
      LoggingService.logger.warning('Year in review failed to load', e, st);
      if (!_request.isCurrent(ticket)) return;
      if (_review?.year != _year) {
        _review = null;
        _error = e;
      }
    }
    _loading = false;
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
