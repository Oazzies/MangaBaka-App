import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/features/series/models/related_series.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/models/series_cover.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:mangabaka_app/features/series/models/series_link.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';

mixin SeriesDetailDataMixin<T extends StatefulWidget> on State<T> {
  SeriesService get seriesService;
  Series get series;
  String get selectedTab;

  List<SeriesCover>? covers;
  List<RelatedSeries>? related;
  List<Series>? similar;
  List<Series>? readersAlsoLike;
  List<News>? news;
  List<SeriesCollection>? collections;
  List<SeriesWork>? works;

  List<SeriesLink>? enrichedLinks;
  Series? fullSeries;
  bool isDataLoaded = false;
  bool fetchError = false;
  Object? lastError;

  /// A failed tab keeps its own error, so the page banner stays about the series itself.
  final Map<String, Object> tabErrors = {};

  final Set<String> _tabsLoading = {};
  final LatestRequest _fullRequest = LatestRequest();

  /// Override to hold fetched data until the push transition is over, so a setState never drops frames.
  @protected
  Future<void> whenReadyToApplyData() async {}

  bool _hasTabData(String tab) => switch (tab) {
    'Covers' => covers != null,
    'Related' => related != null,
    'News' => news != null,
    'Collections' => collections != null,
    'Works' => works != null,
    'Similar' => similar != null,
    _ => true,
  };

  Future<void> fetchTabData(String tab) async {
    if (!mounted || _hasTabData(tab) || !_tabsLoading.add(tab)) return;
    final id = series.id;
    if (tabErrors.containsKey(tab)) setState(() => tabErrors.remove(tab));

    try {
      switch (tab) {
        case 'Covers':
          final data = await seriesService.fetchSeriesCovers(id);
          if (mounted) setState(() => covers = data);
        case 'Related':
          final data = await seriesService.fetchSeriesRelated(id);
          if (mounted) setState(() => related = data);
        case 'News':
          final data = await seriesService.fetchSeriesNews(id);
          if (mounted) setState(() => news = data);
        case 'Collections':
          final data = await seriesService.fetchSeriesCollections(id);
          if (mounted) setState(() => collections = data);
        case 'Works':
          final data = await seriesService.fetchSeriesWorks(id);
          if (mounted) setState(() => works = data);
        case 'Similar':
          if (readersAlsoLike == null) _fetchReadersAlsoLike(id);
          final data = await seriesService.fetchSeriesSimilar(id);
          if (mounted) setState(() => similar = data);
      }
    } catch (e) {
      seriesService.logger.warning('Error fetching tab "$tab" data: $e');
      if (mounted) setState(() => tabErrors[tab] = e);
    } finally {
      _tabsLoading.remove(tab);
    }
  }

  // Not awaited: the beta readers-also-like endpoint must never hold up or take down the similar list.
  void _fetchReadersAlsoLike(String id) {
    seriesService
        .fetchSeriesReadersAlsoLike(id)
        .then((data) {
          if (mounted) setState(() => readersAlsoLike = data);
        })
        .catchError((Object e) {
          seriesService.logger.warning('Error fetching readers-also-like: $e');
          if (mounted) setState(() => readersAlsoLike = const []);
        });
  }

  /// [refresh] skips the series cache, for a retry or an explicit refresh.
  Future<void> fetchFullData({bool refresh = false}) async {
    final ticket = _fullRequest.begin();
    final id = series.id;
    // Not Future.wait: a links failure must not fail the page; only a failed series fetch does.
    final linksFuture = seriesService
        .fetchSeriesLinks(id)
        .then<List<SeriesLink>?>((links) => links)
        .catchError((Object e) {
          seriesService.logger.warning('Error fetching series links: $e');
          return null;
        });
    final seriesFuture = refresh
        ? seriesService.refreshSeries(id)
        : seriesService.fetchSeries(id);

    try {
      // Series first: its error, arriving while nothing awaited it yet, would be reported as unhandled.
      final full = await seriesFuture;
      final links = await linksFuture;

      await whenReadyToApplyData();
      if (!mounted || !_fullRequest.isCurrent(ticket)) return;
      setState(() {
        enrichedLinks = links;
        fullSeries = full;
        isDataLoaded = true;
        fetchError = false;
        lastError = null;
      });
      if (selectedTab != 'Info') fetchTabData(selectedTab);
    } catch (e) {
      seriesService.logger.warning('Error fetching full data: $e');
      await whenReadyToApplyData();
      if (!mounted || !_fullRequest.isCurrent(ticket)) return;
      setState(() {
        isDataLoaded = true;
        fetchError = true;
        lastError = e;
      });
    }
  }
}
