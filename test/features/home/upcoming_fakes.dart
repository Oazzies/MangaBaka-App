import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/features/home/models/upcoming_series.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/home/services/upcoming_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

SeriesWork work(
  int id, {
  int? series,
  String day = '2099-01-01',
  String volume = '1',
  String medium = 'paperback',
  String publisher = 'Viz',
  String isbn = '',
  String? image,
}) => SeriesWork(
  id: 'w$id',
  seriesId: series ?? id,
  seriesTitle: 'Series ${series ?? id}',
  subTitle: '',
  countType: 'main',
  releaseDate: day,
  sequenceString: volume,
  pages: 0,
  imageUrl: image,
  medium: medium,
  publisher: publisher,
  isbn: isbn,
);

/// Bundled: a network cover would start the image cache, whose plugin and timers fail a test.
const String fakeCover = 'assets/mangabaka512.png';

UpcomingSeries seriesInfo(
  int id, {
  String rating = 'safe',
  String type = 'manga',
  int? rank,
}) => UpcomingSeries(
  id: '$id',
  title: 'Series $id',
  coverUrl: fakeCover,
  type: type,
  contentRating: rating,
  popularityRank: rank,
);

class SignedOut extends Fake with ChangeNotifier implements ProfileAuthService {
  @override
  bool get isLoggedIn => false;
}

/// Serves [pages] in order and answers series lookups from [known], or a cover for any id.
class FakeUpcomingHome extends Fake implements HomeService {
  final List<List<SeriesWork>> pages;
  final Map<String, UpcomingSeries>? known;
  DateTime today;
  bool failPages = false;
  bool failSeries = false;
  final List<int> pageCalls = [];
  final List<List<String>> seriesCalls = [];

  FakeUpcomingHome(this.pages, {this.known, DateTime? today})
    : today = today ?? DateTime(2099);

  /// Like the API: the rows of all [pages] in one list, from [today] until [days] later.
  @override
  Future<PagedList<SeriesWork>> fetchUpcomingPage(
    int page, {
    int limit = 50,
    int days = 365,
  }) async {
    pageCalls.add(page);
    if (failPages) throw TimeoutException('offline');
    final end = DateTime(today.year, today.month, today.day + days);
    final rows = [
      for (final w in pages.expand((p) => p))
        if (UpcomingData.dayOf(w) case final day
            when day == null || !(day.isAfter(end) || day.isBefore(today)))
          w,
    ];
    return PagedList(
      rows.skip((page - 1) * limit).take(limit).toList(),
      hasNext: rows.length > page * limit,
      total: rows.length,
    );
  }

  @override
  Future<List<UpcomingSeries>> fetchUpcomingSeries(List<String> ids) async {
    seriesCalls.add(ids);
    if (failSeries) throw TimeoutException('offline');
    final known = this.known;
    return [
      for (final id in ids)
        if (known == null) seriesInfo(int.parse(id)) else ?known[id],
    ];
  }

  @override
  void dispose() {}
}

/// 50 works, a full page, so the service expects another one after it.
List<SeriesWork> fullPage(int from, String day) => [
  for (var i = 0; i < UpcomingService.pageSize; i++) work(from + i, day: day),
];

UpcomingService upcomingService(FakeUpcomingHome home) =>
    UpcomingService(home: home, auth: SignedOut(), now: () => home.today);
