import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/home/models/home_layout.dart';
import 'package:mangabaka_app/features/home/services/home_extras_service.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/home/services/publisher_covers.dart';
import 'package:mangabaka_app/features/home/services/upcoming_service.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';

part 'home_feed_loading_part.dart';

/// The Home feed's data, shared by the phone and desktop screens.
class HomeFeedController extends ChangeNotifier {
  static final _logger = LoggingService.logger;

  final HomeService _home;
  final ProfileAuthService _auth;
  final LibraryService? _library;
  final bool _ownsHome;

  final LatestRequest _rails = LatestRequest();
  final LatestRequest _trendingRequest = LatestRequest();
  final LatestRequest _upcomingRequest = LatestRequest();

  final HomeExtrasService _extras;
  final void Function(Iterable<int> ids)? _onStacksShown;
  final HomeLayout Function() _layout;
  late final UpcomingService _upcoming;
  late final PublisherCovers publisherCovers = PublisherCovers(
    _home.fetchPublisherCovers,
  );

  /// [home] defaults to a client this controller owns and closes.
  HomeFeedController({
    required ProfileAuthService auth,
    HomeService? home,
    HomeExtrasService? extras,
    void Function(Iterable<int> ids)? onStacksShown,
    LibraryService? library,
    HomeLayout Function() layout = HomeLayout.stored,
  }) : _auth = auth,
       _library = library,
       _home = home ?? HomeService(),
       _ownsHome = home == null,
       _extras = extras ?? HomeExtrasService(auth: auth, library: library),
       _onStacksShown = onStacksShown,
       _layout = layout {
    _upcoming = UpcomingService(home: _home, auth: auth, library: library);
  }

  List<Series> forYou = const [];
  List<Series> trending = const [];
  List<Series> rising = const [];
  List<Series> hiddenGems = const [];
  List<Series> newReleases = const [];
  List<TopGenreRail> genreRails = const [];
  UpcomingData upcoming = UpcomingData.empty;

  /// Held here rather than in the rails, which the feed's list disposes when they scroll away.
  List<Publisher> publishers = const [];
  List<StackSummary> stacks = const [];

  List<StackSummary> followedStacks = const [];
  List<News> news = const [];
  BecauseYouRead because = (seed: null, series: const []);

  /// The user's own releases of the coming days.
  List<UpcomingRelease> yourWeek = const [];

  /// False: nothing is featured right now, so [stacks] holds the newest ones.
  bool stacksFeatured = true;

  String? _trendingType;
  String? get trendingType => _trendingType;
  int _trendingWindowDays = 7;
  int get trendingWindowDays => _trendingWindowDays;

  bool loadingRails = true;

  /// The sections that have had an answer. The others hold their place until then, and what one
  /// load brings appears together.
  final Set<HomeSection> _answered = {};

  /// The sections whose last load failed.
  final Set<HomeSection> _failed = {};
  bool hasFailed(HomeSection section) => _failed.contains(section);

  Future<void>? _running;

  bool isWaiting(HomeSection section) =>
      loadingRails &&
      !_answered.contains(section) &&
      isAvailable(section) &&
      (!section.comesAndGoes ||
          SettingsManager().filledHomeSections.contains(section.name));

  /// Signed out, the sections of an account have nothing to show and cannot be customized.
  bool isAvailable(HomeSection section) => _signedIn || !section.needsAccount;

  /// Genre rails still to come, whose names are not known yet.
  int get pendingGenreRails =>
      isWaiting(HomeSection.topGenres) ? HomeService.genreRailCount : 0;

  bool loadingTrending = true;
  bool loadingMoreUpcoming = false;
  bool upcomingLoadMoreFailed = false;

  bool _signedIn = false;
  String? _userId;
  bool _started = false;
  bool _disposed = false;

  void start() {
    if (_started) return;
    _started = true;
    _signedIn = _auth.isLoggedIn;
    _userId = _auth.cachedProfile?.id;
    _auth.addListener(_onAuthChanged);
    _syncing = _library?.syncStatus.value.isSyncing ?? false;
    _library?.syncStatus.addListener(_onSync);
    refresh();
  }

  /// The auth service also notifies for token refreshes and profile reloads,
  /// which change nothing Home shows.
  void _onAuthChanged() {
    final signedIn = _auth.isLoggedIn;
    final userId = _auth.cachedProfile?.id;
    final switched = _userId != null && userId != null && userId != _userId;
    if (userId != null) _userId = userId;
    if (signedIn == _signedIn && !switched) return;
    _signedIn = signedIn;
    if (!signedIn) _userId = null;
    _forgetAccount();
    refresh();
  }

  bool _syncing = false;

  /// The library came in and Home has not looked at it yet.
  bool _librarySynced = false;

  void _onSync() {
    final before = _syncing;
    _syncing = _library!.syncStatus.value.isSyncing;
    if (!before || _syncing || !_signedIn) return;
    _librarySynced = true;
    if (!loadingRails) _joinLibrary();
  }

  /// Nothing of one account stays on screen for the next.
  void _forgetAccount() {
    _librarySynced = false;
    forYou = const [];
    genreRails = const [];
    followedStacks = const [];
    because = (seed: null, series: const []);
    yourWeek = const [];
    _answered.removeWhere((s) => s.needsAccount);
    _failed.removeWhere((s) => s.needsAccount);
  }

  Future<void> refresh() => _load(_layout().visible.toSet());

  /// Loads what failed and nothing else. Answers whether everything is there now.
  Future<bool> retryFailed() => _retryFailed();

  /// Loads what the user just brought back; everything else is already here.
  Future<void> layoutChanged() async {
    final visible = _layout().visible.toSet();
    final missing = visible.difference(_answered);
    if (missing.isEmpty) return _notify();
    await _load(loadingRails ? visible : missing);
  }

  static const int _weekDays = 7;

  void _setUpcoming(UpcomingData data) {
    upcoming = data;
    yourWeek = _signedIn
        ? data.libraryUntil(_upcoming.dayAfter(_weekDays))
        : const [];
  }

  /// What the calendar loaded, so opening it again starts there.
  void keepUpcoming(UpcomingData data) {
    final shorter = data.works.length < upcoming.works.length;
    if (_disposed || (shorter && !_upcoming.isStale(upcoming))) return;
    _setUpcoming(data);
    _notify();
  }

  /// A page of For You for its full list.
  Future<SeriesSearchResult> searchForYou(
    String query, {
    String? sortBy,
    String? type,
    Map<String, dynamic>? extraParams,
  }) => _home.searchForYou(
    query,
    sortBy: sortBy,
    type: type,
    extraParams: extraParams,
  );

  /// The type and period [trending] was loaded for.
  (String?, int) _trendingShown = (null, 7);
  (String?, int) get _trendingPicked => (_trendingType, _trendingWindowDays);

  /// After a failure the old list stays, unless it belongs to another choice.
  void _setTrending(List<Series>? list) {
    if (list != null || _trendingShown != _trendingPicked) {
      trending = list ?? const [];
    }
    _trendingShown = _trendingPicked;
    loadingTrending = false;
    list == null
        ? _failed.add(HomeSection.trending)
        : _failed.remove(HomeSection.trending);
  }

  Future<List<Series>?> _fetchTrending() =>
      _home.fetchTrending(type: _trendingType, windowDays: _trendingWindowDays);

  void setTrendingType(String? type) {
    if (type == _trendingType) return;
    _trendingType = type;
    _reloadTrending();
  }

  void setTrendingWindow(int days) {
    if (days == _trendingWindowDays) return;
    _trendingWindowDays = days;
    _reloadTrending();
  }

  /// Keeps the old results on screen while reloading so the spotlight does not blink.
  Future<void> _reloadTrending() async {
    final ticket = _trendingRequest.begin();
    loadingTrending = true;
    _notify();
    final list = await _fetchTrending();
    if (!_isCurrent(_trendingRequest, ticket)) return;
    _setTrending(list);
    _notify();
  }

  Future<void> loadMoreUpcoming() async {
    if (loadingMoreUpcoming || !upcoming.hasMore || loadingRails) return;
    final ticket = _upcomingRequest.begin();
    loadingMoreUpcoming = true;
    upcomingLoadMoreFailed = false;
    _notify();
    try {
      final next = await _upcoming.next(upcoming);
      if (!_isCurrent(_upcomingRequest, ticket)) return;
      _setUpcoming(next);
    } catch (e, st) {
      if (!_isCurrent(_upcomingRequest, ticket)) return;
      _logger.warning('Upcoming page failed', e, st);
      upcomingLoadMoreFailed = true;
    }
    loadingMoreUpcoming = false;
    _notify();
  }

  bool _isCurrent(LatestRequest request, int ticket) =>
      !_disposed && request.isCurrent(ticket);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _rails.invalidate();
    _trendingRequest.invalidate();
    _upcomingRequest.invalidate();
    if (_started) {
      _auth.removeListener(_onAuthChanged);
      _library?.syncStatus.removeListener(_onSync);
    }
    if (_ownsHome) _home.dispose();
    super.dispose();
  }
}
