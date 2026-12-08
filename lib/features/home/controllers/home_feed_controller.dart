import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/home/services/upcoming_loader.dart';
import 'package:mangabaka_app/features/home/widgets/home_publishers_rail.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// The Home feed's data, shared by the phone and desktop screens.
class HomeFeedController extends ChangeNotifier {
  static final _logger = LoggingService.logger;

  final HomeService _home;
  final ProfileAuthService _auth;
  final bool _ownsHome;

  final LatestRequest _rails = LatestRequest();
  final LatestRequest _trendingRequest = LatestRequest();
  final LatestRequest _upcomingRequest = LatestRequest();

  final PublisherSearchService? _publisherSearch;

  /// [home] defaults to a client this controller owns and closes.
  HomeFeedController({
    required ProfileAuthService auth,
    HomeService? home,
    PublisherSearchService? publisherSearch,
  }) : _auth = auth,
       _home = home ?? HomeService(),
       _ownsHome = home == null,
       _publisherSearch = publisherSearch;

  List<Series> forYou = const [];
  List<Series> trending = const [];
  List<Series> rising = const [];
  List<Series> hiddenGems = const [];
  List<Series> newReleases = const [];
  List<TopGenreRail> genreRails = const [];
  UpcomingData upcoming = UpcomingData.empty;

  /// Held here rather than in the rail, which the feed's list disposes when it scrolls away.
  List<Publisher> publishers = const [];

  String? _trendingType;
  String? get trendingType => _trendingType;
  int _trendingWindowDays = 7;
  int get trendingWindowDays => _trendingWindowDays;

  bool loadingRails = true;
  bool loadingTrending = true;
  bool showForYou = false;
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
    refresh();
  }

  Future<void> refresh() async {
    final ticket = _rails.begin();
    final trendingTicket = _trendingRequest.begin();
    _upcomingRequest.invalidate();
    loadingRails = true;
    // Results already on screen stay while the new ones load.
    loadingTrending = trending.isEmpty;
    loadingMoreUpcoming = false;
    upcomingLoadMoreFailed = false;
    _notify();

    // The readiness probe gates only For You, so it runs beside the other rails.
    final forYouFuture = _home.fetchForYouReadiness().then(
      (r) async => (r?.isReady ?? false) ? await _home.fetchForYou() : null,
    );
    final trendingFuture = _home.fetchTrending(
      type: _trendingType,
      windowDays: _trendingWindowDays,
    );
    final risingFuture = _home.fetchRising();
    final gemsFuture = _home.fetchHiddenGems();
    final newFuture = _home.fetchNewReleases();
    final genresFuture = _home.fetchTopGenreRails();
    final upcomingFuture = UpcomingData.load(_home);
    final search = _publisherSearch;
    final publishersFuture = search == null
        ? Future<List<Publisher>?>.value()
        : HomePublishersRail.load(search);

    final forYouList = await forYouFuture;
    final trendingList = await trendingFuture;
    final risingList = await risingFuture;
    final gemsList = await gemsFuture;
    final newList = await newFuture;
    final genres = await genresFuture;
    final upcomingData = await upcomingFuture;
    final publisherList = await publishersFuture;
    if (!_isCurrent(_rails, ticket)) return;

    forYou = forYouList ?? const [];
    showForYou = forYouList != null;
    rising = risingList;
    hiddenGems = gemsList;
    newReleases = newList;
    genreRails = genres;
    upcoming = upcomingData;
    // A failed reload keeps the publishers already shown.
    if (publisherList != null) publishers = publisherList;
    loadingRails = false;
    if (_trendingRequest.isCurrent(trendingTicket)) {
      trending = trendingList;
      loadingTrending = false;
    }
    _notify();
    await _resolveUpcomingLibrary();
  }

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
    final list = await _home.fetchTrending(
      type: _trendingType,
      windowDays: _trendingWindowDays,
    );
    if (!_isCurrent(_trendingRequest, ticket)) return;
    trending = list;
    loadingTrending = false;
    _notify();
  }

  Future<void> loadMoreUpcoming() async {
    if (loadingMoreUpcoming || !upcoming.hasMore || loadingRails) return;
    final ticket = _upcomingRequest.begin();
    loadingMoreUpcoming = true;
    upcomingLoadMoreFailed = false;
    _notify();
    try {
      final next = await upcoming.loadMore(_home);
      if (!_isCurrent(_upcomingRequest, ticket)) return;
      upcoming = next;
    } catch (e, st) {
      if (!_isCurrent(_upcomingRequest, ticket)) return;
      _logger.warning('Upcoming page failed', e, st);
      upcomingLoadMoreFailed = true;
    }
    loadingMoreUpcoming = false;
    _notify();
    await _resolveUpcomingLibrary();
  }

  /// Applied only if no page or refresh replaced the list meanwhile.
  Future<void> _resolveUpcomingLibrary() async {
    final base = upcoming;
    final resolved = await base.withLibrary();
    if (_disposed || !identical(upcoming, base)) return;
    upcoming = resolved;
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
    if (_started) _auth.removeListener(_onAuthChanged);
    if (_ownsHome) _home.dispose();
    super.dispose();
  }
}
