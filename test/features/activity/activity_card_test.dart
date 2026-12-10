import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/models/activity_query.dart';

import '../../support/activity_fixtures.dart';

void main() {
  group('ActivityCard.tryParse', () {
    test('reads a series session card', () {
      final card = ActivityCard.tryParse(ActivityFixtures.seriesCard(920));
      expect(card, isA<ActivitySeriesCard>());
      card as ActivitySeriesCard;
      expect(card.id, '3h:s:920');
      expect(card.series.id, '920');
      expect(card.series.title, 'Vagabond');
      expect(card.startedAt, DateTime.utc(2026, 11, 17, 12, 19));
      expect(card.endedAt, DateTime.utc(2026, 11, 17, 17, 27));
      expect(card.updateCount, 11);
      expect(card.state?.from, 'reading');
      expect(card.state?.to, 'completed');
      expect(card.rating?.from, 75);
      expect(card.rating?.to, 80);
      expect(card.chapter?.from, 94);
      expect(card.chapter?.to, 189);
      expect(card.volume, isNull);
      expect(card.isPrivate, isNull);
    });

    test('null changes, an added state and the owner privacy flag', () {
      final json = ActivityFixtures.seriesCard(
        7712,
        state: const {'from': null, 'to': 'considering'},
        rating: null,
        progress: null,
      )..['is_private'] = true;
      final card = ActivityCard.tryParse(json)! as ActivitySeriesCard;
      expect(card.state!.from, isNull);
      expect(card.state!.to, 'considering');
      expect(card.rating, isNull);
      expect(card.chapter, isNull);
      expect(card.volume, isNull);
      expect(card.isPrivate, isTrue);
    });

    test('reads a bulk card', () {
      final card = ActivityCard.tryParse(
        ActivityFixtures.bulkCard(action: 'removed', count: 51),
      );
      expect(card, isA<ActivityBulkCard>());
      card as ActivityBulkCard;
      expect(card.action, ActivityBulkAction.removed);
      expect(card.seriesCount, 51);
      expect(card.updateCount, 51);
    });

    test('null timestamps parse as null', () {
      final json = ActivityFixtures.bulkCard()
        ..['started_at'] = null
        ..['ended_at'] = null;
      final card = ActivityCard.tryParse(json)!;
      expect(card.startedAt, isNull);
      expect(card.endedAt, isNull);
    });

    test('skips kinds and bulk actions it does not know', () {
      expect(ActivityCard.tryParse({'kind': 'review', 'id': 'x'}), isNull);
      expect(
        ActivityCard.tryParse(ActivityFixtures.bulkCard(action: 'merged')),
        isNull,
      );
      final noSeries = ActivityFixtures.seriesCard(1)..remove('series');
      expect(ActivityCard.tryParse(noSeries), isNull);
    });
  });

  test('listFrom keeps good cards around bad ones', () {
    final cards = ActivityCard.listFrom([
      ActivityFixtures.seriesCard(1),
      {'kind': 'review'},
      'not a card',
      {'kind': 'series', 'id': 'broken', 'series': 'oops'},
      ActivityFixtures.bulkCard(),
    ]);
    expect(cards.map((c) => c.id), ['3h:s:1', '3h:b:997170:added']);
    expect(ActivityCard.listFrom(null), isEmpty);
  });

  test('listFrom reads an activity_feed block data list', () {
    final block = {
      'key': 'activity_feed',
      'data': {
        'cards': [ActivityFixtures.seriesCard(6862)],
      },
    };
    final cards = ActivityCard.listFrom(
      (block['data'] as Map<String, dynamic>)['cards'],
    );
    expect(cards.single, isA<ActivitySeriesCard>());
  });

  group('ActivityQuery.toParams', () {
    test('sends only what is set', () {
      expect(const ActivityQuery().toParams(), isEmpty);
    });

    test('sends window and filters as the API names them', () {
      const query = ActivityQuery(
        window: ActivityWindow.oneDay,
        seriesIds: [920, 3391],
        eventTypes: [ActivityEventType.progressUpdate],
        eventTypesNot: [ActivityEventType.entryAdded],
        notContentRatings: ['pornographic'],
      );
      expect(query.toParams(), {
        'window': '1d',
        'series_id': [920, 3391],
        'event_type': ['progress_update'],
        'event_type_not': ['entry_added'],
        'not_content_rating': ['pornographic'],
      });
    });
  });
}
