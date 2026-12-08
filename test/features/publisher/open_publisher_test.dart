import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/screens/publisher_detail_screen.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/publisher/utils/open_publisher.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoSeries extends Fake implements SeriesService {}

class _SlowPublishers extends Fake implements PublisherSearchService {
  final lookup = Completer<List<Publisher>>();
  int searches = 0;

  @override
  Future<List<Publisher>> searchPublishers({
    String? query,
    int? page,
    int? limit,
    String? sortBy,
  }) {
    searches++;
    return lookup.future;
  }

  @override
  Future<Publisher> getPublisher(String id) async =>
      Publisher(id: id, name: 'Shueisha');

  @override
  Future<PublisherStats> getStats(String id) async =>
      const PublisherStats(seriesCount: 0);

  @override
  Future<List<SimilarPublisher>> getSimilar(String id) async => const [];

  @override
  Future<List<Series>> getShelf(
    String publisherId,
    PublisherShelf shelf, {
    int limit = 20,
  }) async => const [];
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    await resetServiceLocator();
    getIt.registerSingleton<SeriesService>(_NoSeries());
    LocalizationService.resetForTesting();
    await LocalizationService().init();
  });

  testWidgets('a double tap during the lookup opens the publisher once', (
    tester,
  ) async {
    final publishers = _SlowPublishers();
    getIt.registerSingleton<PublisherSearchService>(publishers);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => openPublisherByName(context, 'Shueisha'),
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.tap(find.text('open'));
    publishers.lookup.complete([Publisher(id: '35', name: 'Shueisha')]);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(publishers.searches, 1);
    expect(
      find.byType(PublisherDetailScreen, skipOffstage: false),
      findsOneWidget,
    );
  });
}
