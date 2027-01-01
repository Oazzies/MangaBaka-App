import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/controllers/year_in_review_controller.dart';
import 'package:mangabaka_app/features/profile/models/year_in_review.dart';

import '../../support/year_in_review_fixtures.dart';

/// Holds each year back until it is let go.
class _Slow extends FakeYearInReview {
  final Map<int, Completer<void>> gates = {};

  _Slow() : super(years: const [2028, 2027, 2026]);

  @override
  Future<YearInReview> load(int year) async {
    await (gates[year] = Completer<void>()).future;
    return super.load(year);
  }
}

void main() {
  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
  });
  tearDown(resetServiceLocator);

  test('the year on screen stays until the next has loaded', () async {
    final service = _Slow();
    final controller = YearInReviewController(service, 2028)..load();
    addTearDown(controller.dispose);
    service.gates[2028]!.complete();
    await pumpEventQueue();
    expect(controller.review!.year, 2028);

    controller.select(2027);
    expect(controller.year, 2027);
    expect(controller.review!.year, 2028);

    controller.select(2026);
    service.gates[2026]!.complete();
    await pumpEventQueue();
    service.gates[2027]!.complete();
    await pumpEventQueue();
    expect(controller.review!.year, 2026);
  });

  test('a failure clears the page and can be retried', () async {
    final service = FakeYearInReview()
      ..failure = NetworkException(message: 'offline');
    final controller = YearInReviewController(service, 2026);
    addTearDown(controller.dispose);
    await controller.load();
    expect(controller.error, isA<NetworkException>());
    expect(controller.review, isNull);

    service.failure = null;
    await controller.load();
    expect(controller.error, isNull);
    expect(controller.review!.year, 2026);
  });

  test('a failed reload keeps the year on screen', () async {
    final service = FakeYearInReview();
    final controller = YearInReviewController(service, 2026);
    addTearDown(controller.dispose);
    await controller.load();
    service.failure = NetworkException(message: 'offline');
    await controller.load();
    expect(controller.review!.year, 2026);
    expect(controller.error, isNull);
  });

  test('loads until the newest answer is in', () async {
    final service = _Slow();
    final controller = YearInReviewController(service, 2028)..load();
    addTearDown(controller.dispose);
    final first = service.gates[2028]!;
    controller.load();
    first.complete();
    await pumpEventQueue();
    expect(controller.loading, isTrue);
    service.gates[2028]!.complete();
    await pumpEventQueue();
    expect(controller.loading, isFalse);
  });

  test('closing the page while it loads is safe', () async {
    final service = _Slow();
    final controller = YearInReviewController(service, 2026)..load();
    controller.dispose();
    service.gates[2026]!.complete();
    await pumpEventQueue();
  });
}
