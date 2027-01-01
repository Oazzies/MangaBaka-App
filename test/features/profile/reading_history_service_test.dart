import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/models/activity_query.dart';
import 'package:mangabaka_app/features/activity/services/activity_service.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/reading_history_service.dart';

import '../../support/activity_fixtures.dart';

class _Auth extends ChangeNotifier with Fake implements ProfileAuthService {
  String? account = 'u1';

  @override
  bool get isLoggedIn => account != null;

  @override
  MbProfile? get cachedProfile =>
      account == null ? null : MbProfile(id: account!, role: '', scopes: []);

  void signInAs(String? id) {
    account = id;
    notifyListeners();
  }
}

/// Serves [cards], newest first, in pages of [size]; the cursor is the next index.
class _Activity extends Fake implements ActivityService {
  List<ActivityCard> cards = [];
  int size = 2;
  final List<String?> cursors = [];
  final List<ActivityQuery> queries = [];
  Object? failure;
  Completer<void>? hold;

  @override
  Future<ActivityPage> mine({
    ActivityQuery query = const ActivityQuery(),
    String? cursor,
    int limit = 30,
  }) async {
    cursors.add(cursor);
    queries.add(query);
    await hold?.future;
    if (failure case final failure?) throw failure;
    final start = int.parse(cursor ?? '0');
    final end = (start + size).clamp(0, cards.length);
    return ActivityPage(
      cards: cards.sublist(start, end),
      cursor: '$end',
      hasMore: end < cards.length,
    );
  }
}

ActivityCard _card(int id, DateTime at, {int updates = 1}) =>
    ActivityCard.tryParse(
      ActivityFixtures.seriesCard(
        id,
        started: at.toUtc().toIso8601String(),
        ended: at.toUtc().toIso8601String(),
        updates: updates,
      ),
    )!;

void main() {
  late _Auth auth;
  late _Activity activity;
  late ReadingHistoryService service;

  List<String> ids(List<ActivitySeriesCard> cards) => [
    for (final c in cards) c.series.id,
  ];

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    auth = _Auth();
    activity = _Activity();
    service = ReadingHistoryService(activity: activity, auth: auth);
    activity.cards = [
      _card(6, DateTime(2026, 12, 20, 9)),
      _card(5, DateTime(2026, 12, 1)),
      _card(4, DateTime(2026, 11, 1)),
      _card(3, DateTime(2026, 6, 1)),
      _card(2, DateTime(2026, 2, 1)),
      _card(1, DateTime(2026, 1, 1)),
    ];
  });

  tearDown(() async {
    service.dispose();
    await resetServiceLocator();
  });

  test('reads newest first and stops once it is past the start', () async {
    final cards = await service.since(DateTime(2026, 11));
    expect(ids(cards), ['6', '5', '4']);
    expect(activity.cursors, [null, '2']);
  });

  test('asks for reading and state changes in short sessions', () async {
    await service.since(DateTime(2026, 11));
    final query = activity.queries.first;
    expect(query.window, ActivityWindow.threeHours);
    expect(query.eventTypes, [
      ActivityEventType.progressUpdate,
      ActivityEventType.stateChange,
    ]);
    expect(activity.queries.toSet(), {query});
  });

  test('count cards of an import are left out', () async {
    activity.cards = [
      ActivityCard.tryParse(ActivityFixtures.bulkCard(action: 'updated'))!,
      _card(1, DateTime(2026, 11, 5)),
    ];
    expect(ids(await service.since(DateTime(2026, 11))), ['1']);
  });

  test('a second read only fetches what may have changed', () async {
    await service.since(DateTime(2026));
    activity
      ..cursors.clear()
      ..cards = [
        _card(7, DateTime(2026, 12, 21)),
        _card(6, DateTime(2026, 12, 20, 11), updates: 4),
        ...activity.cards.skip(1),
      ];

    final cards = await service.since(DateTime(2026, 2));
    expect(activity.cursors, [null, '2']);
    expect(ids(cards), ['7', '6', '5', '4', '3', '2']);
    expect(cards[1].updateCount, 4);
  });

  test('an earlier start than before reads the older part too', () async {
    await service.since(DateTime(2026, 11));
    expect(ids(await service.since(DateTime(2026, 2))), [
      '6',
      '5',
      '4',
      '3',
      '2',
    ]);
  });

  test('two callers at once share one read', () async {
    activity.hold = Completer();
    final both = [service.since(DateTime(2026)), service.since(DateTime(2026))];
    await pumpEventQueue();
    activity.hold!.complete();
    final results = await Future.wait(both);
    expect(ids(results[0]), ids(results[1]));
    // The second only checks the newest page again.
    expect(activity.cursors, [null, '2', '4', null]);
  });

  test('another account never sees the first one\'s reading', () async {
    await service.since(DateTime(2026));
    auth.signInAs('u2');
    activity
      ..cursors.clear()
      ..cards = [_card(9, DateTime(2026, 12, 2))];
    expect(ids(await service.since(DateTime(2026))), ['9']);
  });

  test('signing out during a read ends it', () async {
    activity.hold = Completer();
    final read = service.since(DateTime(2026));
    final ended = expectLater(read, throwsA(isA<SessionExpiredException>()));
    await pumpEventQueue();
    auth.signInAs(null);
    activity.hold!.complete();
    await ended;
    expect(activity.cursors, hasLength(1));
  });

  test('a failed read keeps what was read before', () async {
    await service.since(DateTime(2026));
    activity.failure = NetworkException(message: 'offline');
    await expectLater(
      service.since(DateTime(2026)),
      throwsA(isA<NetworkException>()),
    );
    activity
      ..failure = null
      ..cursors.clear();
    expect(await service.since(DateTime(2026)), hasLength(6));
    expect(activity.cursors, hasLength(1));
  });

  group('looking for a single session', () {
    final year = DateTime(2026);

    test('reads no further than the first that fits', () async {
      expect(await service.hasAny(year, (c) => c.series.id == '5'), isTrue);
      expect(activity.cursors, [null]);
    });

    test('reads on to the start when none fits', () async {
      expect(await service.hasAny(year, (c) => false), isFalse);
      expect(activity.cursors, [null, '2', '4']);
    });

    test('does not read again what is held', () async {
      await service.since(year);
      activity.cursors.clear();
      expect(await service.hasAny(year, (c) => c.series.id == '1'), isTrue);
      expect(
        await service.hasAny(DateTime(2026, 2), (c) => c.series.id == '1'),
        isFalse,
      );
      expect(activity.cursors, isEmpty);
    });

    test('leaves a later read complete', () async {
      await service.hasAny(year, (c) => true);
      expect(ids(await service.since(year)), ['6', '5', '4', '3', '2', '1']);
    });

    test('never answers from the previous account', () async {
      await service.since(year);
      activity.cards = [];
      auth.signInAs('u2');
      expect(await service.hasAny(year, (c) => true), isFalse);
    });
  });
}
