import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/screens/publisher_detail_screen.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoSeries extends Fake implements SeriesService {}

class _Publishers extends Fake implements PublisherSearchService {
  Object? detailError;
  Object? statsError;
  int detailCalls = 0;
  int statsCalls = 0;
  int shelfCalls = 0;

  @override
  Future<Publisher> getPublisher(String id) async {
    detailCalls++;
    if (detailError != null) throw detailError!;
    return Publisher(id: id, name: 'Shueisha');
  }

  @override
  Future<PublisherStats> getStats(String id) async {
    statsCalls++;
    if (statsError != null) throw statsError!;
    return const PublisherStats(seriesCount: 3);
  }

  @override
  Future<List<SimilarPublisher>> getSimilar(String id) async => const [];

  @override
  Future<List<Series>> getShelf(
    String publisherId,
    PublisherShelf shelf, {
    int limit = 20,
  }) async {
    shelfCalls++;
    return const [];
  }
}

Future<void> _pump(WidgetTester tester, _Publishers fake) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  getIt.registerSingleton<PublisherSearchService>(fake);
  await tester.pumpWidget(
    const MaterialApp(home: PublisherDetailScreen(publisherId: '35')),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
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

  testWidgets('a missing publisher says so and offers no retry', (
    tester,
  ) async {
    final fake = _Publishers()
      ..detailError = ApiException(message: 'gone', statusCode: 404);
    await _pump(tester, fake);

    expect(find.text("That couldn't be found."), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(fake.shelfCalls, 0);
  });

  testWidgets('retrying stats reloads stats alone', (tester) async {
    final fake = _Publishers()
      ..statsError = NetworkException(message: 'offline');
    await _pump(tester, fake);

    expect(
      find.text("Couldn't reach MangaBaka. Check your connection."),
      findsOneWidget,
    );
    fake.statsError = null;
    await tester.tap(find.text('Retry'));
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }

    expect(fake.statsCalls, 2);
    expect(fake.detailCalls, 1);
    expect(fake.shelfCalls, PublisherShelf.values.length);
    expect(find.text('Retry'), findsNothing);
  });
}
