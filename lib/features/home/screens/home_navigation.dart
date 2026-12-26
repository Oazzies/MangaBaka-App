import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/browse/screens/mix_screen.dart';
import 'package:mangabaka_app/features/browse/utils/browse_navigation.dart';
import 'package:mangabaka_app/features/home/controllers/home_feed_controller.dart';
import 'package:mangabaka_app/features/home/screens/home_customize_screen.dart';
import 'package:mangabaka_app/features/home/screens/upcoming_works_screen.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/my_stacks_screen.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

/// Where Home's sections lead, the same from the phone and the desktop screen.
class HomeNavigation {
  final BuildContext context;
  final HomeFeedController feed;

  const HomeNavigation(this.context, this.feed);

  static String _text(String key) => LocalizationService().translate(key);

  static String genreTitle(TopGenre genre) =>
      _text('top_in_genre').replaceAll('{genre}', genre.name);

  String get becauseTitle => _text(
    'home_because_title',
  ).replaceAll('{title}', feed.because.seed?.title ?? '');

  Future<void> _push(Widget screen) =>
      Navigator.of(context).push(AppTransitions.slideRight(screen));

  void trending() => _push(
    BrowseResultsScreen(
      sortType: _text('trending'),
      sortBy: feed.trendingWindowDays == 30 ? 'trending_30d' : 'trending_7d',
      type: feed.trendingType,
    ),
  );

  void genre(TopGenre genre) => _push(
    BrowseResultsScreen(
      sortType: genreTitle(genre),
      sortBy: 'score_desc',
      tagId: '${genre.tagId}',
    ),
  );

  /// No sort of its own: the recommendations come ranked.
  void forYou() => _push(
    BrowseResultsScreen(
      sortType: _text('for_you'),
      sortBy: '',
      source: feed.searchForYou,
    ),
  );

  void newReleases() => _push(
    BrowseResultsScreen(
      sortType: _text('new_releases'),
      sortBy: HomeService.newReleaseSort,
      params: HomeService.newReleaseParams(),
    ),
  );

  void because() => _push(MixScreen(seed: feed.because.seed));

  void calendar({DateTime? day, bool onlyLibrary = false}) =>
      UpcomingWorksScreen.open(
        context,
        initial: feed.upcoming,
        day: day,
        onlyLibrary: onlyLibrary,
        onLoaded: feed.keepUpcoming,
      );

  void publishers() => BrowseNavigation.showPublishers(context);

  void news() => MainScreen.setTabIndex(NavTabs.news);

  void followedStacks() => MyStacksScreen.open(context, followed: true);

  Future<void> customize() async {
    await _push(const HomeCustomizeScreen());
    await feed.layoutChanged();
  }
}
