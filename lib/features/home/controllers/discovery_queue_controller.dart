import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';

class DiscoveryQueueController extends ChangeNotifier {
  final HomeService _homeService;
  final LibraryService _libraryService;
  final ProfileAuthService _authService;

  final _logger = LoggingService.logger;

  List<Series> _queue = const [];
  int _currentIndex = 0;
  int _reviewedCount = 0;
  int _addedCount = 0;

  bool _isLoading = true;
  bool _isActionInProgress = false;
  bool _isReady = true;
  bool _isCompleted = false;
  bool _isSignedOut = false;
  String? _errorMessage;

  DiscoveryQueueController({
    HomeService? homeService,
    LibraryService? libraryService,
    ProfileAuthService? authService,
  }) : _homeService = homeService ?? HomeService(),
       _libraryService = libraryService ?? getIt<LibraryService>(),
       _authService = authService ?? getIt<ProfileAuthService>() {
    _authService.addListener(_onAuthChanged);
  }

  ProfileAuthService get auth => _authService;

  List<Series> get queue => _queue;
  int get currentIndex => _currentIndex;
  int get reviewedCount => _reviewedCount;
  int get addedCount => _addedCount;

  bool get isLoading => _isLoading;
  bool get isActionInProgress => _isActionInProgress;
  bool get isReady => _isReady;
  bool get isCompleted => _isCompleted;
  bool get isSignedOut => _isSignedOut;
  String? get errorMessage => _errorMessage;

  Series? get currentSeries =>
      (_currentIndex >= 0 && _currentIndex < _queue.length)
      ? _queue[_currentIndex]
      : null;

  int get totalCount => _queue.length;
  int get remainingCount =>
      (_queue.length - _currentIndex).clamp(0, _queue.length);

  double get progress =>
      _queue.isEmpty ? 0.0 : (_currentIndex / _queue.length).clamp(0.0, 1.0);

  bool get hasItems => _queue.isNotEmpty;

  bool _disposed = false;

  /// Bumped per [loadQueue]; a load superseded by a newer one (restart) drops its result.
  int _loadGeneration = 0;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _onAuthChanged() {
    if (_queue.isEmpty && _isSignedOut == _authService.isLoggedIn) loadQueue();
  }

  Future<void> loadQueue({int limit = 20}) async {
    final generation = ++_loadGeneration;
    _isLoading = true;
    _queue = const [];
    _errorMessage = null;
    _isCompleted = false;
    _isSignedOut = !_authService.isLoggedIn;
    _notify();

    if (_isSignedOut) {
      _isLoading = false;
      _isReady = false;
      _notify();
      return;
    }

    try {
      final readiness = await _homeService.fetchForYouReadiness(
        throwOnError: true,
      );
      if (_disposed || generation != _loadGeneration) return;
      if (readiness != null && !readiness.isReady) {
        _isReady = false;
        _isLoading = false;
        _notify();
        return;
      }

      _isReady = true;
      final items = await _homeService.fetchForYou(
        limit: limit,
        throwOnError: true,
      );
      if (_disposed || generation != _loadGeneration) return;
      _queue = items ?? const [];
      _currentIndex = 0;
      _reviewedCount = 0;
      _addedCount = 0;
      _isCompleted = false;
      _isLoading = false;
      _logger.info('DiscoveryQueue loaded ${_queue.length} series');
    } catch (e, st) {
      if (_disposed || generation != _loadGeneration) return;
      _logger.severe('Failed to load discovery queue: $e', e, st);
      _errorMessage = ErrorMessages.keyFor(e);
      _isLoading = false;
    }

    _notify();
  }

  Future<bool> addToLibrary(String state) async {
    final series = currentSeries;
    if (series == null || _isActionInProgress) return false;

    _isActionInProgress = true;
    _notify();

    try {
      await _libraryService.createLibraryEntry(series.id, state);
      _addedCount++;
      _reviewedCount++;
      _currentIndex++;
      if (_currentIndex >= _queue.length) {
        _isCompleted = true;
      }
      return true;
    } catch (e, st) {
      _logger.severe('Failed to add series ${series.id} to library: $e', e, st);
      rethrow;
    } finally {
      _isActionInProgress = false;
      _notify();
    }
  }

  void skip() {
    if (currentSeries == null || _isActionInProgress) return;
    _reviewedCount++;
    _currentIndex++;
    if (_currentIndex >= _queue.length) {
      _isCompleted = true;
    }
    _notify();
  }

  Future<void> markNotInterested() async {
    final series = currentSeries;
    if (series == null || _isActionInProgress) return;

    _isActionInProgress = true;
    _notify();

    try {
      await SettingsManager().dismissRecommendation(series.id);
      _reviewedCount++;
      _currentIndex++;
      if (_currentIndex >= _queue.length) {
        _isCompleted = true;
      }
    } finally {
      _isActionInProgress = false;
      _notify();
    }
  }

  void restart() {
    loadQueue();
  }

  @override
  void dispose() {
    _disposed = true;
    _authService.removeListener(_onAuthChanged);
    _homeService.dispose();
    super.dispose();
  }
}
