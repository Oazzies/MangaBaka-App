import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';

void main() {
  late AppDatabase db;
  late StatisticsService service;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    db = AppDatabase.forTesting(NativeDatabase.memory());
    service = StatisticsService(db);
  });

  tearDown(() async {
    await db.close();
    await resetServiceLocator();
  });

  Future<void> add(
    String id, {
    String rating = 'safe',
    String state = 'reading',
    String publishers = '[]',
    String genres = '[]',
    int? chapters,
    int? volumes,
    int? rereads,
    int? score,
  }) async {
    await db
        .into(db.seriesTable)
        .insert(
          SeriesTableCompanion.insert(
            id: id,
            title: 'S$id',
            coverUrl: '',
            description: '',
            status: const drift.Value(''),
            isLicensed: const drift.Value(''),
            hasAnime: const drift.Value(''),
            contentRating: drift.Value(rating),
            type: const drift.Value(''),
            publishers: drift.Value(publishers),
            genres: drift.Value(genres),
            lastUpdated: drift.Value(DateTime.now().toIso8601String()),
          ),
        );
    await db
        .into(db.libraryEntriesTable)
        .insert(
          LibraryEntriesTableCompanion.insert(
            id: 'e$id',
            state: state,
            seriesId: id,
            progressChapter: drift.Value(chapters),
            progressVolume: drift.Value(volumes),
            numberOfRereads: drift.Value(rereads),
            rating: drift.Value(score),
          ),
        );
  }

  test('an empty library reads as zeros', () async {
    final stats = await service.getStatistics();
    expect(stats.totals, StatisticsService.emptyTotals);
    expect(stats.highestRated, isNull);
    expect(stats.mostReread, isNull);
    expect(stats.topPublishers, isEmpty);
    expect(stats.topGenres, isEmpty);
    expect(stats.scoreSpread, isEmpty);
  });

  test('totals come from one pass over the library', () async {
    await add('1', state: 'completed', chapters: 10, volumes: 2, score: 80);
    await add('2', state: 'dropped', chapters: 5, rereads: 3, score: 60);
    await add('3', chapters: 7, volumes: 1, rereads: 1);
    await add('4', state: 'completed');

    final totals = (await service.getStatistics()).totals;
    expect(totals.totalSeries, 4);
    expect(totals.chaptersRead, 22);
    expect(totals.volumesRead, 3);
    expect(totals.totalRereads, 4);
    expect(totals.meanScore, 70);
    expect(totals.completionRate, 50);
    expect(totals.finishRate, closeTo(66.67, 0.01));
  });

  test('content preferences filter every figure', () async {
    await add('1', chapters: 10, score: 90);
    await add('2', rating: 'suggestive', chapters: 20, score: 40);

    final all = await service.getStatistics();
    expect(all.totals.totalSeries, 2);
    expect(all.totals.chaptersRead, 30);
    expect(all.highestRated?.series.id, '1');

    final safe = await service.getStatistics(contentPreferences: ['safe']);
    expect(safe.totals.totalSeries, 1);
    expect(safe.totals.chaptersRead, 10);
    expect(safe.totals.meanScore, 90);

    final suggestive = await service.getStatistics(
      contentPreferences: ['suggestive'],
    );
    expect(suggestive.highestRated?.series.id, '2');
  });

  test('highlights pick the top rated and most reread series', () async {
    await add('1', score: 70, rereads: 0);
    await add('2', score: 95, rereads: 2);
    await add('3', rereads: 5);

    final stats = await service.getStatistics();
    expect(stats.highestRated?.series.id, '2');
    expect(stats.mostReread?.series.id, '3');
  });

  test('without highlights only the totals are read', () async {
    await add('1', score: 70, rereads: 2, publishers: '["Shueisha"]');
    await add('2', genres: '["action"]');

    final stats = await service.getStatistics(highlights: false);
    expect(stats.totals.totalSeries, 2);
    expect(stats.highestRated, isNull);
    expect(stats.mostReread, isNull);
    expect(stats.topPublishers, isEmpty);
    expect(stats.topGenres, isEmpty);
    expect(stats.scoreSpread, isEmpty);
  });

  test('top publishers count library series per publisher', () async {
    await add('1', publishers: '["Shueisha","Viz Media"]');
    await add('2', publishers: '["Shueisha"]');
    // The same publisher twice on one series counts once.
    await add('3', publishers: '["Viz Media","Viz Media"]');
    await add('4', rating: 'erotica', publishers: '["Kodansha"]');
    await add('5', publishers: 'not json');
    await add('6');

    final all = await service.getStatistics();
    expect(all.topPublishers.map((p) => (p.name, p.count)).toList(), [
      ('Shueisha', 2),
      ('Viz Media', 2),
      ('Kodansha', 1),
    ]);

    final safe = await service.getStatistics(contentPreferences: ['safe']);
    expect(safe.topPublishers.map((p) => p.name).toList(), [
      'Shueisha',
      'Viz Media',
    ]);
  });

  test('top genres count library series per genre', () async {
    await add('1', genres: '["action","drama"]');
    await add('2', genres: '["drama","drama"]');
    await add('3', rating: 'erotica', genres: '["romance"]');
    await add('4', genres: 'not json');

    final all = await service.getStatistics();
    expect(all.topGenres.map((g) => (g.name, g.count)).toList(), [
      ('drama', 2),
      ('action', 1),
      ('romance', 1),
    ]);

    final safe = await service.getStatistics(contentPreferences: ['safe']);
    expect(safe.topGenres.map((g) => g.name).toList(), ['drama', 'action']);
  });

  test('only the eight most common genres are kept', () async {
    await add('1', genres: '["a","b","c","d","e","f","g","h","i"]');
    await add('2', genres: '["i"]');

    final names = (await service.getStatistics()).topGenres.map((g) => g.name);
    expect(names, ['i', 'a', 'b', 'c', 'd', 'e', 'f', 'g']);
  });

  test('scores fall into ten steps of ten', () async {
    for (final (i, score) in [1, 10, 11, 90, 91, 100, 0, null].indexed) {
      await add('$i', score: score);
    }
    expect((await service.getStatistics()).scoreSpread, [
      2, 1, 0, 0, 0, 0, 0, 0, 1, 2, //
    ]);
  });
}
