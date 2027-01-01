import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/profile/controllers/reading_history_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/statistics_fixtures.dart';

void main() {
  final now = DateTime(2027, 1, 20);
  late FakeReadingHistory history;
  late ReadingHistoryController controller;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    history = FakeReadingHistory(StatisticsFixtures.monthly(now, [30, 50]));
    controller = ReadingHistoryController(history, clock: () => now);
  });

  tearDown(() async {
    controller.dispose();
    await resetServiceLocator();
  });

  test(
    'reads twelve months, and all of last year while that is reviewed',
    () async {
      Future<DateTime> askedAt(DateTime time) async {
        final controller = ReadingHistoryController(history, clock: () => time);
        addTearDown(controller.dispose);
        await controller.load();
        return history.asked.last;
      }

      expect(await askedAt(DateTime(2027, 1, 20)), DateTime(2026));
      expect(await askedAt(DateTime(2027, 2, 28)), DateTime(2026));
      expect(await askedAt(DateTime(2027, 3)), DateTime(2026, 4));
      expect(await askedAt(DateTime(2027, 12, 31)), DateTime(2027));
    },
  );

  test('a longer read adds nothing to the chart', () async {
    history.cards = [
      StatisticsFixtures.card(1, DateTime(2026, 1, 9), chapters: 7),
      StatisticsFixtures.card(2, now, chapters: 5),
    ];
    await controller.load();
    expect(controller.months.single.chapters, 5);
  });

  test('a failed reload keeps the months on screen', () async {
    await controller.load();
    history.failure = NetworkException(message: 'offline');
    await controller.load();
    expect(controller.months.map((m) => m.chapters), [30, 50]);
    expect(controller.error, isNull);
  });

  test('hidden content ratings do not count', () async {
    history.cards = [
      StatisticsFixtures.card(1, now, chapters: 5),
      StatisticsFixtures.card(
        2,
        now,
        chapters: 90,
        contentRating: 'pornographic',
      ),
    ];
    await SettingsManager().setContentPreferences(['safe', 'suggestive']);
    await controller.load();
    expect(controller.months.single.chapters, 5);
  });

  test('a load of the previous account never lands', () async {
    final wait = Completer<void>();
    history.hold = wait.future;
    final load = controller.load();
    controller.clear();
    wait.complete();
    await load;
    expect(controller.months, isEmpty);
    expect(controller.loaded, isFalse);
  });
}
