part of 'home_feed_controller.dart';

extension _HomeFeedLoading on HomeFeedController {
  Future<void> _load(Set<HomeSection> wanted) =>
      _running = _loadSections(wanted);

  Future<bool> _retryFailed() async {
    Set<HomeSection> left() => _failed.intersection(_layout().visible.toSet());
    if (left().contains(HomeSection.trending) && trending.isEmpty) {
      loadingTrending = true;
      _notify();
    }
    if (loadingRails) await _running;
    final before = left();
    // A newer load has started in the meantime and covers them.
    if (!_disposed && !loadingRails && before.isNotEmpty) await _load(before);
    return before.isEmpty || left().length < before.length;
  }

  Future<void> _loadSections(Set<HomeSection> wanted) async {
    final ticket = _rails.begin();
    loadingRails = true;
    final failed = <HomeSection>{};
    Future<T?> only<T>(HomeSection section, Future<T?> Function() load) async {
      if (!wanted.contains(section)) return null;
      final answer = await load();
      if (answer == null) failed.add(section);
      return answer;
    }

    final wantsTrending = wanted.contains(HomeSection.trending);
    final trendingTicket = wantsTrending ? _trendingRequest.begin() : null;
    // Results already on screen stay while the new ones load.
    if (wantsTrending) {
      loadingTrending = trending.isEmpty || _trendingShown != _trendingPicked;
    }
    final wantsUpcoming =
        wanted.contains(HomeSection.upcoming) ||
        wanted.contains(HomeSection.yourWeek);
    if (wantsUpcoming) {
      _upcomingRequest.invalidate();
      loadingMoreUpcoming = false;
      upcomingLoadMoreFailed = false;
    }
    _notify();

    // Together, so the slowest one decides how long it takes.
    final forYouAnswer = only(HomeSection.forYou, () async {
      final readiness = await _home.fetchForYouReadiness();
      if (readiness == null) return null;
      return readiness.isReady ? await _home.fetchForYou() : const <Series>[];
    });
    final trendingAnswer = only(HomeSection.trending, _fetchTrending);
    final risingAnswer = only(HomeSection.rising, _home.fetchRising);
    final gemsAnswer = only(HomeSection.hiddenGems, _home.fetchHiddenGems);
    final newAnswer = only(HomeSection.newReleases, _home.fetchNewReleases);
    final genresAnswer = only(HomeSection.topGenres, _home.fetchTopGenreRails);
    final upcomingAnswer = wantsUpcoming
        ? _loadUpcoming(week: wanted.contains(HomeSection.yourWeek))
        : Future<UpcomingData?>.value();
    final publishersAnswer = only(HomeSection.publishers, _extras.publishers);
    final stacksAnswer = only(HomeSection.stacks, _extras.stacks);
    final followedAnswer = only(
      HomeSection.followedStacks,
      _extras.followedStacks,
    );
    final newsAnswer = only(HomeSection.news, _extras.latestNews);
    final becauseAnswer = only(
      HomeSection.becauseYouRead,
      _extras.becauseYouRead,
    );

    // Null is a section left out, or a failed reload: either way what is shown stays.
    final forYouList = await forYouAnswer ?? forYou;
    final trendingList = await trendingAnswer;
    final risingList = await risingAnswer ?? rising;
    final gemsList = await gemsAnswer ?? hiddenGems;
    final newList = await newAnswer ?? newReleases;
    final genres = await genresAnswer ?? genreRails;
    final upcomingData = await upcomingAnswer;
    final publisherList = await publishersAnswer ?? publishers;
    final stackList = await stacksAnswer;
    final followed = await followedAnswer ?? followedStacks;
    final newsList = await newsAnswer ?? news;
    final becauseRail = await becauseAnswer ?? because;
    if (!_isCurrent(_rails, ticket)) return;

    forYou = forYouList;
    rising = risingList;
    hiddenGems = gemsList;
    newReleases = newList;
    genreRails = genres;
    publishers = publisherList;
    stacks = stackList?.items ?? stacks;
    stacksFeatured = stackList?.featured ?? stacksFeatured;
    followedStacks = followed;
    news = newsList;
    because = becauseRail;
    _setUpcoming(upcomingData ?? upcoming);
    if (upcomingData == null) {
      failed.addAll(const [HomeSection.upcoming, HomeSection.yourWeek]);
    }
    // Trending can have moved on to another choice by now, so it keeps its own.
    final settled = wanted.difference(const {HomeSection.trending});
    _failed
      ..removeAll(settled)
      ..addAll(settled.intersection(failed).where(isAvailable));
    if (trendingTicket != null && _trendingRequest.isCurrent(trendingTicket)) {
      _setTrending(trendingList);
    }
    final shownStacks = [...stacks, ...followedStacks];
    if (shownStacks.isNotEmpty) {
      _onStacksShown?.call(shownStacks.map((s) => s.id));
    }
    _answered.addAll(wanted);
    loadingRails = false;
    _rememberFilled(wanted);
    _notify();
    if (_librarySynced) await _joinLibrary();
  }

  /// After a first sign-in Home loads before the library is in. Looks again only at what is made
  /// from the library; the releases themselves are already here.
  Future<void> _joinLibrary() async {
    final ticket = _rails.begin();
    final layout = _layout();
    final found =
        because.series.isEmpty && layout.shows(HomeSection.becauseYouRead)
        ? await _extras.becauseYouRead()
        : null;
    final known = upcoming;
    final marked = await _upcoming.withLibrary(known);
    if (!_isCurrent(_rails, ticket)) return;
    _librarySynced = false;
    if (identical(upcoming, known)) _setUpcoming(marked);
    because = found ?? because;
    _rememberFilled({
      for (final s in const [HomeSection.yourWeek, HomeSection.becauseYouRead])
        if (layout.shows(s)) s,
    });
    _notify();
  }

  void _rememberFilled(Set<HomeSection> wanted) {
    final filled = {
      if (yourWeek.isNotEmpty) HomeSection.yourWeek,
      if (because.series.isNotEmpty) HomeSection.becauseYouRead,
      if (followedStacks.isNotEmpty) HomeSection.followedStacks,
    };
    final settings = SettingsManager();
    final before = HomeSection.named(settings.filledHomeSections);
    settings.setFilledHomeSections([
      for (final s in HomeSection.values)
        if ((wanted.contains(s) ? filled : before).contains(s)) s.name,
    ]);
  }

  Future<UpcomingData?> _loadUpcoming({required bool week}) async {
    try {
      final first = await _upcoming.first();
      return week && _signedIn
          ? await _upcoming.through(first, HomeFeedController._weekDays)
          : first;
    } catch (e, st) {
      HomeFeedController._logger.warning('Upcoming releases failed', e, st);
      return null;
    }
  }
}
