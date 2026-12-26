import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/widgets/login/scope_gate.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_auth_gate.dart';

/// What readers of [seed] also like; empty without a seed that has enough to show.
typedef BecauseYouRead = ({Series? seed, List<Series> series});

/// Home's sections that live on other features' services. Each answers null on failure, so a
/// failed reload can keep what is on screen, and empty when there is nothing to show.
class HomeExtrasService {
  static final _logger = LoggingService.logger;

  final ProfileAuthService _auth;
  final LibraryService? _library;
  final SeriesService? _series;
  final NewsService? _news;
  final StackService? _stacks;
  final PublisherSearchService? _publishers;
  final DateTime Function() _now;

  HomeExtrasService({
    required ProfileAuthService auth,
    LibraryService? library,
    SeriesService? series,
    NewsService? news,
    StackService? stacks,
    PublisherSearchService? publishers,
    DateTime Function()? now,
  }) : _auth = auth,
       _library = library,
       _series = series,
       _news = news,
       _stacks = stacks,
       _publishers = publishers,
       _now = now ?? DateTime.now;

  static const int publisherCount = 12;
  static const int _stackCount = 12;
  static const int _newsCount = 10;

  static const int _seedPool = 12;
  static const int _seedTries = 3;
  static const int _fewest = 5;
  static const int _goodRating = 70;
  static const Set<String> _readStates = {'reading', 'rereading', 'completed'};

  static const BecauseYouRead _nothingRead = (seed: null, series: []);

  Future<T?> _orNull<T>(String label, Future<T> Function() load) async {
    try {
      return await load();
    } catch (e, st) {
      _logger.warning('Home $label failed', e, st);
      return null;
    }
  }

  Future<List<Publisher>?> publishers() => _orNull(
    'publishers',
    () async =>
        await _publishers?.searchPublishers(
          limit: publisherCount,
          sortBy: PublisherSearchService.sortSeriesCountDesc,
        ) ??
        const [],
  );

  /// Not featured: nothing is right now, so these are the newest ones.
  Future<({List<StackSummary> items, bool featured})?> stacks() => _orNull(
    'stacks',
    () async {
      final service = _stacks;
      if (service == null) {
        return (items: const <StackSummary>[], featured: true);
      }
      final featured = await service.browse(featured: true, limit: _stackCount);
      if (featured.items.isNotEmpty) {
        return (items: featured.items, featured: true);
      }
      final newest = await service.browse(limit: _stackCount);
      return (items: newest.items, featured: false);
    },
  );

  Future<List<StackSummary>?> followedStacks() =>
      _orNull('followed stacks', () async {
        final service = _stacks;
        if (service == null || stackAccess(_auth) != ScopeAccess.ready) {
          return const [];
        }
        return (await service.followed(limit: _stackCount)).items;
      });

  /// The News tab's own first page, so the two share one request when the app starts.
  Future<List<News>?> latestNews() => _orNull('news', () async {
    final news = await _news?.fetchNews(limit: AppConstants.defaultPageLimit);
    return news?.take(_newsCount).toList() ?? const [];
  });

  /// Another recent favourite each day; one whose readers like too little that is new to the
  /// user gives way to the next.
  Future<BecauseYouRead?> becauseYouRead() =>
      _orNull('because you read', () async {
        final library = _library;
        final service = _series;
        if (library == null || service == null || !_auth.isLoggedIn) {
          return _nothingRead;
        }
        final entries = await library.watchEntriesFromDb().first;
        final known = {for (final e in entries) e.series.id};
        for (final seed in _seeds(entries).take(_seedTries)) {
          final liked = await service.fetchSeriesReadersAlsoLike(seed.id);
          final fresh = [
            for (final s in liked)
              if (!known.contains(s.id)) s,
          ];
          if (fresh.length >= _fewest) return (seed: seed, series: fresh);
        }
        return _nothingRead;
      });

  List<Series> _seeds(List<LibraryEntry> entries) {
    final never = DateTime.utc(1970);
    final read = [
      for (final e in entries)
        if (_readStates.contains(e.state) &&
            (e.rating ?? _goodRating) >= _goodRating)
          e,
    ]..sort((a, b) => (b.updatedAt ?? never).compareTo(a.updatedAt ?? never));
    final pool = [for (final e in read.take(_seedPool)) e.series];
    if (pool.isEmpty) return pool;
    final now = _now();
    final day = DateTime.utc(now.year, now.month, now.day);
    final start = day.difference(never).inDays % pool.length;
    return [...pool.skip(start), ...pool.take(start)];
  }
}
